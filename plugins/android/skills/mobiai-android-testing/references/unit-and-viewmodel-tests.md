# Unit and ViewModel Tests

JVM tests in `src/test`. They verify isolated business logic with fakes, builders and
virtual time. No Android framework, no network, no database.

## Shared infrastructure

### `sharedTest` source set

Helpers used by both JVM and instrumented tests (`MainDispatcherRule`, builders, mothers)
live in `src/sharedTest/java` and are added to both source sets:

```kotlin
// app/build.gradle.kts
android {
    sourceSets {
        getByName("test") { java.directories.add("src/sharedTest/java") }
        getByName("androidTest") { java.directories.add("src/sharedTest/java") }
    }
}
```

On AGP versions without `java.directories`, use `java.srcDir("src/sharedTest/java")`.

### `MainDispatcherRule`

Exposes its scheduler so `runTest` and the ViewModel share virtual time:

```kotlin
@OptIn(ExperimentalCoroutinesApi::class)
class MainDispatcherRule(
    val scheduler: TestCoroutineScheduler = TestCoroutineScheduler(),
    private val testDispatcher: TestDispatcher = UnconfinedTestDispatcher(scheduler),
) : TestWatcher() {
    override fun starting(description: Description?) = Dispatchers.setMain(testDispatcher)
    override fun finished(description: Description?) = Dispatchers.resetMain()
}
```

## Test data

### Builder with DSL

```kotlin
class CartItemBuilder {
    private var productId = "product-1"
    private var quantity = 1

    fun withProductId(productId: String) = apply { this.productId = productId }
    fun withQuantity(quantity: Int) = apply { this.quantity = quantity }

    fun build() = CartItem(productId = productId, quantity = quantity)
}

fun cartItem(block: CartItemBuilder.() -> Unit = {}) = CartItemBuilder().apply(block).build()
```

Builder defaults must be valid. Avoid defaults based on the current time; when a builder
needs dates, let tests pass them from a fixed clock.

### Object mother and UI state mother

```kotlin
object ProductMother {
    fun coffee(stock: Int = 2) = product {
        withId("id-coffee")
        withName("Coffee")
        withPrice(4.50)
        withStock(stock)
    }
}

object ProductListUiStateMother {
    fun success(
        products: List<ProductWithPromotion> = listOf(ProductWithPromotion(ProductMother.coffee())),
        selectedCategory: String? = null,
    ) = ProductListUiState.Success(products = products, selectedCategory = selectedCategory)
}
```

## Test doubles

### Fake repository (default)

```kotlin
class FakeProductRepository : ProductRepository {
    private val products = MutableStateFlow<List<Product>>(emptyList())

    fun setProducts(value: List<Product>) {
        products.value = value
    }

    override fun getProducts(): Flow<List<Product>> = products.asStateFlow()

    override fun getProductById(id: String): Flow<Product?> =
        products.map { list -> list.find { it.id == id } }

    override suspend fun refreshProducts() = Unit
}
```

### Stub for a single edge case

```kotlin
class FailingProductRepositoryStub(private val exception: Throwable) : ProductRepository {
    override fun getProducts(): Flow<List<Product>> = flow { throw exception }
    override fun getProductById(id: String): Flow<Product?> = flowOf()
    override suspend fun refreshProducts() = Unit
}
```

### Fake system clock

`Clock` (interface, `core/domain/util`) and `SystemClock` (app implementation,
`core/data/util`) live in `main`; see "Time: Clock in core" in the skill. Unit tests use:

```kotlin
// src/test/.../core/fakes/FakeSystemClock.kt
class FakeSystemClock(
    private var currentTime: Instant = Instant.parse("2026-04-03T10:00:00Z"),
) : Clock {
    fun setTime(time: Instant) {
        currentTime = time
    }

    fun advanceTime(seconds: Long) {
        currentTime = currentTime.plusSeconds(seconds)
    }

    override fun now(): Instant = currentTime
}
```

Always start from a fixed `Instant`, never from `Instant.now()`.

### Controllable fake (observe loading)

When a test must check what happens *while* a request is pending, let the test decide
when it completes:

```kotlin
class FakeConfigRepository : ConfigRepository {
    private val requests = mutableListOf<CompletableDeferred<Result<Config>>>()
    val requestCount get() = requests.size

    override suspend fun getConfig(): Result<Config> =
        CompletableDeferred<Result<Config>>().also { requests += it }.await()

    fun respond(result: Result<Config>) {
        check(requests.isNotEmpty()) { "The configuration has not been requested" }
        check(requests.last().complete(result)) { "The last request was already answered" }
    }
}
```

## Use case tests

Given/When/Then with fakes and builders. Assert on the result, not on internal calls.

```kotlin
class AddToCartUseCaseTest {
    private val cartRepository = FakeCartItemRepository()
    private val productRepository = FakeProductRepository()
    private val useCase = AddToCartUseCase(cartRepository, productRepository)

    @Test
    fun `given insufficient stock when invoke then throws InsufficientStock`() = runTest {
        // Given
        val product = product { withStock(2) }
        productRepository.setProducts(listOf(product))

        // When
        val error = runCatching { useCase(product.id, quantity = 5) }.exceptionOrNull()

        // Then
        assertTrue(error is AppError.Validation.InsufficientStock)
        assertEquals(2, (error as AppError.Validation.InsufficientStock).available)
    }

    @Test
    fun `given enough stock when invoke then adds the item to the cart`() = runTest {
        val product = product { withStock(10) }
        productRepository.setProducts(listOf(product))

        useCase(product.id, quantity = 3)

        val item = cartRepository.getCartItems().first().single()
        assertEquals(product.id, item.productId)
        assertEquals(3, item.quantity)
    }
}
```

### When a mock is the right tool

Use MockK when the behavior *is* the interaction, for example that invalid input never
reaches a repository:

```kotlin
@Test
fun `given zero quantity when invoke then no repository is called`() = runTest {
    val productRepository = mockk<ProductRepository>()
    val cartRepository = mockk<CartItemRepository>()
    val useCase = AddToCartUseCase(cartRepository, productRepository)

    runCatching { useCase("id", quantity = 0) }

    coVerify(exactly = 0) { productRepository.getProductById(any()) }
    coVerify(exactly = 0) { cartRepository.addToCart(any(), any()) }
}
```

### Time-dependent logic

```kotlin
@Test
fun `given active promotion when time passes its end then discount disappears`() = runTest {
    val clock = FakeSystemClock()
    val promotion = promotion {
        withStartTime(clock.now().minusSeconds(10))
        withEndTime(clock.now().plusSeconds(5))
    }
    // ... set fakes and create the use case with `clock`
    val summary = useCase()

    assertEquals(10.0, summary.first().discountTotal)
    clock.advanceTime(6)
    assertEquals(0.0, summary.first().discountTotal)
}
```

## ViewModel tests

Build the ViewModel with **real use cases over fakes**; a factory function with default
fakes keeps each test short.

```kotlin
class ProductListViewModelTest {
    @get:Rule
    val mainDispatcherRule = MainDispatcherRule()

    private fun createViewModel(
        products: ProductRepository = FakeProductRepository(),
        settings: FakeSettingsRepository = FakeSettingsRepository(),
    ) = ProductListViewModel(
        getProductsUseCase = GetProductsUseCase(products, settings, FakeSystemClock()),
        settingsRepository = settings,
    )

    @Test
    fun `given products when initialized then emits success state`() =
        runTest(mainDispatcherRule.scheduler) {
            val products = FakeProductRepository().apply { setProducts(listOf(product())) }

            val viewModel = createViewModel(products = products)

            viewModel.uiState.test {
                val state = awaitItem() as ProductListUiState.Success
                assertEquals(1, state.products.size)
                cancelAndIgnoreRemainingEvents()
            }
        }

    @Test
    fun `given selected category when set category then filters products`() =
        runTest(mainDispatcherRule.scheduler) {
            val pasta = product { withId("2"); withCategory("pasta") }
            val products = FakeProductRepository().apply {
                setProducts(listOf(product { withId("1"); withCategory("meat") }, pasta))
            }
            val viewModel = createViewModel(products = products)

            viewModel.uiState.test {
                awaitItem()

                viewModel.setCategory(pasta.category)

                val state = awaitItem() as ProductListUiState.Success
                assertEquals(listOf(pasta.id), state.products.map { it.product.id })
                cancelAndIgnoreRemainingEvents()
            }
        }

    @Test
    fun `given repository error when loading then emits error state`() =
        runTest(mainDispatcherRule.scheduler) {
            val viewModel = createViewModel(products = FailingProductRepositoryStub(IOException()))

            viewModel.uiState.test {
                assertTrue(awaitItem() is ProductListUiState.Error)
                cancelAndIgnoreRemainingEvents()
            }
        }
}
```

### One-shot events

```kotlin
@Test
fun `given insufficient stock when increase quantity then emits message event`() =
    runTest(mainDispatcherRule.scheduler) {
        val viewModel = createViewModel(/* product with stock 2, cart with 1 unit */)

        viewModel.events.test {
            viewModel.increaseQuantity(productId = "1", quantity = 5)

            assertTrue(awaitItem() is CartEvent.ShowMessage)
            cancelAndIgnoreRemainingEvents()
        }
    }
```

### Rules for ViewModel tests

- Assert on `uiState` / events, not on private fields or on which use case was called.
- Do not re-test the use case's calculations; one assertion that the ViewModel exposes
  the result is enough.
- Prefer error types or resource ids in `UiState` over user-facing strings, so tests do
  not compare copy.
- `SavedStateHandle`: create it with the initial values (`SavedStateHandle(mapOf("id" to "1"))`)
  and assert the restored state.

Never test an API endpoint. Test the mapper and the repository's error handling with a
fake API instead: see
[integration-tests.md](integration-tests.md#api-endpoints-do-not-test-them).
