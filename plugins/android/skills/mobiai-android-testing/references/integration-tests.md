# Integration Tests

Integration tests verify that several real layers work together. Only the boundaries
the test cannot control are replaced: the server (MockWebServer), the database (Room in
memory) and time.

| Scope | Source set |
|-------|------------|
| Retrofit + serialization + data source/repository mapping | `src/test` (JVM) |
| Room DAOs | `src/androidTest` |
| Repository with network + Room through Hilt | `src/androidTest` |
| ViewModel with real use cases and repositories | `src/androidTest` |

## API tests on the JVM

They run the real Retrofit, OkHttp and serialization configuration against a local
server. They are integration tests even though they live in `src/test`.

```kotlin
class RemoteDataSourceTest {
    private val server = MockWebServer()
    private val json = Json { ignoreUnknownKeys = true } // Same configuration as production.
    private lateinit var dataSource: RemoteDataSource

    @Before
    fun setUp() {
        server.start()
        val retrofit = Retrofit.Builder()
            .baseUrl(server.url("/"))
            .addConverterFactory(json.asConverterFactory("application/json".toMediaType()))
            .build()
        dataSource = RemoteDataSource(retrofit.create(ApiService::class.java))
    }

    @After
    fun tearDown() = server.shutdown()

    @Test
    fun `given saved response when getProducts then maps every product`() = runTest {
        val body = ClassLoader.getSystemResource("products_success.json").readText()
        server.enqueue(MockResponse().setResponseCode(200).setBody(body))

        val result = dataSource.getProducts()

        assertEquals(40, result.getOrThrow().size)
    }

    @Test
    fun `given 404 when getProducts then returns NotFoundError`() = runTest {
        server.enqueue(MockResponse().setResponseCode(404))

        val result = dataSource.getProducts()

        assertTrue(result.exceptionOrNull() is AppError.NotFoundError)
    }

    @Test
    fun `given malformed json when getProducts then returns UnknownError`() = runTest {
        server.enqueue(MockResponse().setResponseCode(200).setBody("not json"))

        assertTrue(dataSource.getProducts().exceptionOrNull() is AppError.UnknownError)
    }

    @Test
    fun `when getPromotions then sends a GET to the promotions endpoint`() = runTest {
        server.enqueue(MockResponse().setResponseCode(200).setBody("""{"promotions":[]}"""))

        dataSource.getPromotions()

        val request = server.takeRequest()
        assertEquals("GET", request.method)
        assertEquals("/data/promotions.json", request.path)
    }
}
```

- Reuse the production `Json` and OkHttp configuration (or the same DI provider) so the
  test catches serialization and client settings; only the base URL changes.
- Cover success, empty body, `[]`/`null` where relevant, malformed JSON, 4xx, 5xx and
  connection drops.
- With OkHttp 5 you may use `mockwebserver3` (`MockResponse.Builder()`); follow what the
  project already uses.

## Shared infrastructure for instrumented tests

### Hilt test runner

```kotlin
class HiltTestRunner : AndroidJUnitRunner() {
    override fun newApplication(cl: ClassLoader?, className: String?, context: Context?): Application =
        super.newApplication(cl, HiltTestApplication::class.java.name, context)
}

// app/build.gradle.kts → defaultConfig
testInstrumentationRunner = "com.example.HiltTestRunner"
```

### MockWebServer rule and URL holder

The rule starts the server and publishes its URL before Hilt builds Retrofit:

```kotlin
object MockWebServerUrlHolder {
    var baseUrl: String = "http://localhost:8080/"
}

class MockWebServerRule : TestWatcher() {
    val server = MockWebServer()

    override fun starting(description: Description?) {
        server.start()
        MockWebServerUrlHolder.baseUrl = server.url("/").toString()
    }

    override fun finished(description: Description?) = server.shutdown()
}
```

### Replacing production modules

```kotlin
@Module
@TestInstallIn(components = [SingletonComponent::class], replaces = [NetworkModule::class])
object TestNetworkModule {
    @Provides @Singleton
    fun provideRetrofit(json: Json): Retrofit = Retrofit.Builder()
        .baseUrl(MockWebServerUrlHolder.baseUrl)
        .addConverterFactory(json.asConverterFactory("application/json".toMediaType()))
        .build()

    // Provide Json and the API exactly as the production module does.
}

@Module
@TestInstallIn(components = [SingletonComponent::class], replaces = [DataModule::class])
object TestDataModule {
    @Provides @Singleton
    fun provideDatabase(): AppDatabase = Room
        .inMemoryDatabaseBuilder(ApplicationProvider.getApplicationContext(), AppDatabase::class.java)
        .build()

    // Bind the real repository implementations, or fakes when the test is about the UI.
}
```

When a test only needs to control what a repository returns (UI and flow tests),
replace the data module with one that binds a **fake** repository instead of starting
MockWebServer.

### Routing dispatcher and JSON assets

A `Dispatcher` serves each endpoint from an asset, so tests describe the scenario, not
the HTTP plumbing:

```kotlin
class ApiDispatcher(
    private val productJson: String,
    private val promotionJson: String = """{"promotions":[]}""",
) : Dispatcher() {
    override fun dispatch(request: RecordedRequest): MockResponse = when {
        request.path?.contains("promotions.json") == true ->
            MockResponse().setResponseCode(200).setBody(promotionJson)
        request.path?.contains("products.json") == true ->
            MockResponse().setResponseCode(200).setBody(productJson)
        else -> MockResponse().setResponseCode(404)
    }
}

class ProductErrorDispatcher : Dispatcher() {
    override fun dispatch(request: RecordedRequest) = MockResponse().setResponseCode(500)
}

fun String.asAsset(): String =
    InstrumentationRegistry.getInstrumentation().context.assets
        .open(this).bufferedReader().use { it.readText() }
```

Assets live in `src/androidTest/assets/` (`product_list_default.json`,
`product_list_updated.json`, ...). Prefer versioned files over large inline strings.

### Waiting for a specific state

```kotlin
suspend fun ReceiveTurbine<ProductListUiState>.awaitSuccessMatching(
    predicate: (ProductListUiState.Success) -> Boolean,
): ProductListUiState.Success {
    while (true) {
        when (val item = awaitItem()) {
            is ProductListUiState.Success -> if (predicate(item)) return item
            is ProductListUiState.Error -> error("Unexpected error: ${item.message}")
            ProductListUiState.Loading -> Unit
        }
    }
}
```

## Room DAO tests

No Hilt: build the in-memory database in each test and close it afterwards.

```kotlin
@RunWith(AndroidJUnit4::class)
class PromotionDaoTest {
    private lateinit var database: AppDatabase
    private lateinit var dao: PromotionDao

    @Before
    fun setUp() {
        database = Room.inMemoryDatabaseBuilder(
            ApplicationProvider.getApplicationContext(),
            AppDatabase::class.java,
        ).build()
        dao = database.promotionDao()
    }

    @After
    fun tearDown() = database.close()

    @Test
    fun givenOldPromotions_whenReplaceAll_thenOnlyNewPromotionsRemain() = runTest {
        dao.insertPromotions(listOf(promotionEntity { withId("old") }))

        dao.replaceAll(listOf(promotionEntity { withId("new") }))

        assertEquals(listOf("new"), dao.getAllPromotions().first().map { it.id })
    }

    @Test
    fun givenSubscribedFlow_whenInsert_thenEmitsUpdatedList() = runTest {
        dao.getAllPromotions().test {
            assertTrue(awaitItem().isEmpty())

            dao.insertPromotions(listOf(promotionEntity { withId("1") }))

            assertEquals("1", awaitItem().single().id)
        }
    }
}
```

## Repository tests with Hilt and MockWebServer

```kotlin
@HiltAndroidTest
@RunWith(AndroidJUnit4::class)
class ProductRepositoryImplTest {
    @get:Rule(order = 0)
    val mockWebServer = MockWebServerRule()

    @get:Rule(order = 1)
    val hilt = HiltAndroidRule(this)

    @Inject lateinit var database: AppDatabase
    @Inject lateinit var repository: ProductRepository

    @Before
    fun setUp() {
        hilt.inject()
        database.clearAllTables()
    }

    @Test
    fun givenValidResponse_whenRefresh_thenRoomEmitsRemoteProducts() = runTest {
        mockWebServer.server.dispatcher = ApiDispatcher("product_list_default.json".asAsset())

        repository.refreshProducts()

        assertEquals(3, repository.getProducts().first { it.size == 3 }.size)
    }

    @Test
    fun givenCachedProductsAndServerError_whenRefresh_thenKeepsPreviousCache() = runTest {
        mockWebServer.server.dispatcher = ApiDispatcher("product_list_default.json".asAsset())
        repository.refreshProducts()

        mockWebServer.server.dispatcher = ProductErrorDispatcher()
        assertFailsWith<AppError.NetworkError> { repository.refreshProducts() }

        assertEquals(3, repository.getProducts().first().size)
    }
}
```

The offline-first contract is best expressed by switching the dispatcher inside one
test: success, then failure, then assert on the cache.

## ViewModel integration tests

Real ViewModel, use cases, repositories, Room and DataStore; only the server is fake.

```kotlin
@HiltAndroidTest
@RunWith(AndroidJUnit4::class)
class ProductListViewModelIntegrationTest {
    @get:Rule(order = 0) val mockWebServer = MockWebServerRule()
    @get:Rule(order = 1) val hilt = HiltAndroidRule(this)
    @get:Rule(order = 2) val mainDispatcherRule = MainDispatcherRule()

    @Inject lateinit var getProductsUseCase: GetProductsUseCase
    @Inject lateinit var settingsRepository: SettingsRepository
    @Inject lateinit var productRepository: ProductRepository

    @Before
    fun setUp() = runTest {
        mockWebServer.server.dispatcher = ApiDispatcher("product_list_default.json".asAsset())
        hilt.inject()
        settingsRepository.clear()
        productRepository.refreshProducts()
    }

    @Test
    fun givenProductsLoaded_whenSortingByPriceAsc_thenListIsOrdered() = runTest {
        val viewModel = ProductListViewModel(getProductsUseCase, settingsRepository)

        viewModel.uiState.test {
            awaitSuccessMatching { it.products.isNotEmpty() }

            viewModel.setSortOption(SortOption.PRICE_ASC)

            val state = awaitSuccessMatching { it.sortOption == SortOption.PRICE_ASC }
            val prices = state.products.map { it.product.price }
            assertEquals(prices.sorted(), prices)
            cancelAndIgnoreRemainingEvents()
        }
    }
}
```

Assert the integration (data flows from the server to the state and reacts to user
actions); leave detailed calculation cases to the use case unit tests.

## Rules

1. Every instrumented test starts from a clean state (`clearAllTables()`, cleared
   DataStore, fresh server dispatcher).
2. `MockWebServerRule` before `HiltAndroidRule` before `MainDispatcherRule`.
3. No mocks in integration tests.
4. Real payloads come from versioned JSON assets or resources, never from the live API.
5. Wait for the state you need with a predicate, and fail on unexpected error states.
6. Restore global holders (such as the base URL) in `@After` if other tests rely on them.
