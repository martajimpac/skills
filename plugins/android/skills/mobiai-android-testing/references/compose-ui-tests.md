# Compose UI Tests

UI tests verify what the user sees and does: each state renders the expected nodes and
each interaction calls the expected callback. They do not re-check business rules that
use case and ViewModel tests already cover.

## Setup

```kotlin
// app/build.gradle.kts
androidTestImplementation(platform(libs.androidx.compose.bom))
androidTestImplementation(libs.androidx.compose.ui.test.junit4)
debugImplementation(libs.androidx.compose.ui.test.manifest) // Provides ComponentActivity
```

## Separate `Screen` from `Content`

The stateful screen gets the ViewModel; the stateless content receives state and
callbacks. Tests target the content.

```kotlin
@Composable
fun SettingsScreen(onBack: () -> Unit, viewModel: SettingsViewModel = hiltViewModel()) {
    val uiState by viewModel.uiState.collectAsStateWithLifecycle()
    SettingsContent(
        uiState = uiState,
        onBack = onBack,
        onInStockOnlyChange = viewModel::setInStockOnly,
        onThemeModeSelected = viewModel::setThemeMode,
    )
}

@Composable
fun SettingsContent(
    uiState: SettingsUiState,
    onBack: () -> Unit,
    onInStockOnlyChange: (Boolean) -> Unit,
    onThemeModeSelected: (ThemeMode) -> Unit,
) { /* UI only */ }
```

## Test class skeleton

```kotlin
class SettingsContentTest {
    @get:Rule
    val composeRule = createAndroidComposeRule<ComponentActivity>()

    private fun createSettingsScreen(
        uiState: SettingsUiState = SettingsUiState(),
        onBack: () -> Unit = {},
        onThemeModeSelected: (ThemeMode) -> Unit = {},
        onInStockOnlyChange: (Boolean) -> Unit = {},
    ) {
        composeRule.setContent {
            AppTheme {
                SettingsContent(uiState, onBack, onInStockOnlyChange, onThemeModeSelected)
            }
        }
    }

    private fun getString(@StringRes id: Int, vararg args: Any) =
        composeRule.activity.getString(id, *args)
}
```

## Finding nodes

Use this order of preference:

1. **Semantics with texts from resources** — what the user and TalkBack perceive:

   ```kotlin
   composeRule.onNodeWithText(getString(R.string.settings_title)).assertIsDisplayed()
   composeRule.onNodeWithContentDescription(getString(R.string.show_password)).performClick()
   ```

2. **Semantics with values from the fixture** — data the test rendered:

   ```kotlin
   createCartScreen(state = cartSuccess())
   composeRule.onNodeWithText(ProductMother.coffee().name).assertIsDisplayed()
   ```

3. **Test tags** for nodes without unique semantics (progress indicators, containers,
   repeated rows). Centralize them in `main` and apply them with `Modifier.testTag`:

   ```kotlin
   object UiTestTag {
       const val CART_LOADING = "cart_loading"
       fun cartItem(productId: String) = "cart_item_$productId"
       fun cartQuantityIncrease(productId: String) = "cart_quantity_increase_$productId"
   }

   composeRule.onNodeWithTag(UiTestTag.CART_LOADING).assertIsDisplayed()
   ```

Never hardcode texts that live in `strings.xml` or that come from the backend:

```kotlin
// ❌ Breaks when copy, locale or backend content changes.
composeRule.onNodeWithText("Reintentar").assertIsDisplayed()
composeRule.onNodeWithText("Al menos 8 caracteres").assertIsDisplayed()

// ✅ Reads the same source the UI reads.
composeRule.onNodeWithText(getString(R.string.retry)).assertIsDisplayed()
composeRule.onNodeWithText(CONFIG.rules.first().text).assertIsDisplayed()
```

When several test classes need the same texts, keep them in one object of the test
source set (for example `LoginTexts`) built from `getString`.

## Rendering each state

```kotlin
@Test
fun givenLoadingState_whenRendered_thenShowsProgress() {
    createCartScreen(state = CartUiState.Loading)

    composeRule.onNodeWithTag(UiTestTag.CART_LOADING).assertIsDisplayed()
}

@Test
fun givenErrorState_whenRendered_thenShowsMessageAndRetry() {
    createCartScreen(state = CartUiState.Error(CartError.Network))

    composeRule.onNodeWithText(getString(R.string.cart_error_network)).assertIsDisplayed()
    composeRule.onNodeWithText(getString(R.string.retry)).assertIsDisplayed()
}

@Test
fun givenItemAtMaxStock_whenRendered_thenIncreaseIsDisabled() {
    val bread = ProductMother.bread(stock = 7)
    val item = cartItemWithPromotion(product = bread, quantity = 7)

    createCartScreen(state = cartSuccess(cartItems = listOf(item)))

    composeRule.onNodeWithTag(UiTestTag.cartQuantityIncrease(bread.id)).assertIsNotEnabled()
}
```

Assert semantic state: `assertIsDisplayed`, `assertExists`, `assertDoesNotExist`,
`assertIsEnabled`/`assertIsNotEnabled`, `assertIsSelected`, `assertIsOn`/`assertIsOff`,
`assert(isHeading())`, `SemanticsProperties.Error`, `LiveRegion`. They also protect
accessibility.

## Verifying callbacks

Capture the callback in a local variable and assert on it:

```kotlin
@Test
fun givenLightTheme_whenDarkClicked_thenEmitsDarkTheme() {
    var selected: ThemeMode? = null
    createSettingsScreen(
        uiState = SettingsUiState(themeMode = ThemeMode.LIGHT),
        onThemeModeSelected = { selected = it },
    )

    composeRule.onNodeWithTag(UiTestTag.settingsThemeOption("dark")).performClick()

    assertEquals(ThemeMode.DARK, selected)
}
```

For gestures, wait for the result instead of sleeping:

```kotlin
composeRule.onNodeWithTag(UiTestTag.cartItem(id)).performTouchInput { swipeRight() }
composeRule.waitUntil(timeoutMillis = 3_000) { removedId != null }
```

## Lists and scrolling

- `performScrollTo()` before interacting with nodes that may be off screen.
- `onNodeWithTag(LIST).performScrollToNode(hasTestTag(productListItem(id)))` for lazy lists.
- Do not assert on item positions unless order is the behavior; then compare the
  positions of the nodes (`fetchSemanticsNode().positionInRoot`).

## Navigation and lifecycle

Use the real activity, navigation, ViewModels and data layer. Hilt only points Retrofit
to MockWebServer (fakes are only for unit tests). These are flow tests: they may chain
several interactions to verify a journey.

```kotlin
@HiltAndroidTest
class LoginFlowTest {
    @get:Rule(order = 0) // Publishes the server URL before Hilt builds Retrofit.
    val mockWebServer = MockWebServerRule()

    @get:Rule(order = 1)
    val hiltRule = HiltAndroidRule(this)

    @get:Rule(order = 2) // Opens the activity, so Hilt must be ready first.
    val composeRule = createAndroidComposeRule<MainActivity>()

    @Before
    fun setUp() {
        mockWebServer.server.dispatcher = ApiDispatcher("login_config.json".asAsset())
        hiltRule.inject()
    }

    @Test
    fun givenValidForm_whenLoginClicked_thenOpensListAndBackLeavesApp() {
        fillInValidForm()

        composeRule.onNodeWithText(string(R.string.login_button)).performClick()

        composeRule.onNodeWithText(string(R.string.list_title)).assertIsDisplayed()
        composeRule.onNodeWithText(string(R.string.login_title)).assertDoesNotExist()
        Espresso.pressBackUnconditionally()
        composeRule.waitUntil(5_000) {
            !composeRule.activityRule.scenario.state.isAtLeast(Lifecycle.State.STARTED)
        }
    }

    @Test
    fun givenTypedEmail_whenRecreated_thenKeepsFormWithoutNewRequest() {
        type(string(R.string.email), "user@")

        composeRule.activityRule.scenario.recreate()

        assertEquals("user@", displayedText(string(R.string.email)))
        assertEquals(1, mockWebServer.server.requestCount)
    }

    @Test
    fun givenForm_whenReturningFromBackground_thenKeepsForm() {
        with(composeRule.activityRule.scenario) {
            moveToState(Lifecycle.State.CREATED)
            moveToState(Lifecycle.State.RESUMED)
        }
        // assert the state survived
    }
}
```

- `string(...)` is the resource helper described in SKILL.md. `MockWebServerRule`,
  `ApiDispatcher`, `asAsset()` and the `TestNetworkModule` that points Retrofit to the
  server are described in [integration-tests.md](integration-tests.md). Never bind a fake
  repository: fakes are only for unit tests.
- Deep links: unit-test the parsing; in an instrumented test, launch the activity with
  the deep-link intent (`ActivityScenario.launch<MainActivity>(intent)`) and assert the
  destination and what back does.
- Keep flow tests few; cover each screen's states with `Content` tests.

## Rules

1. Test the stateless `Content`; the ViewModel has its own tests.
2. Texts come from string resources or fixtures; tags from a single `UiTestTag` object.
3. Prefer semantic assertions; they also verify accessibility.
4. Capture callbacks in variables; one interaction per `Content` test.
5. No `Thread.sleep`; use Compose synchronization, `waitUntil` or `mainClock`.
6. `createAndroidComposeRule<ComponentActivity>()` unless the test needs the real activity.
7. Instrumented test names use `givenX_whenY_thenZ` (no spaces).
