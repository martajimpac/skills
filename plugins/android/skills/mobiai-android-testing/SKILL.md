---
name: mobiai-android-testing
description: Use when writing, reviewing or running tests in an Android project (Kotlin, Jetpack Compose, MVVM, Clean Architecture) — choosing the right test type, building fixtures, fakes and mocks, testing coroutines and Flows, ViewModels, repositories, Hilt, Compose UI, navigation and lifecycle.
license: MIT
compatibility: [claude-code, cursor, copilot, codex]
platforms: [android]
---

# Android Testing

Conventions and patterns for writing deterministic Android tests that verify behavior,
not implementation details.

## When to Use

- Writing or reviewing unit, integration or Compose UI tests in an Android project.
- Deciding which kind of test (and which test double) a behavior needs.
- Building test data, fakes, fixtures or Hilt test modules.
- Running Android test suites.

Related skills — each one has a single responsibility:

| Skill | Responsibility |
|-------|----------------|
| `mobiai-mobile-tdd` | Workflow: write the failing test first (Red-Green-Refactor). |
| `mobiai-write-tests` | Workflow: add tests to existing code or after a fix. |
| `mobiai-android-testing` (this one) | **How** to write Android tests: types, conventions, patterns, checklist. |
| `testing-setup` | Installing and configuring test infrastructure (frameworks, runners, screenshot tests, coverage). |

The workflow skills decide *when* to write a test; this skill decides *what kind* and *how*.

## Testing Standards

1. **Unit tests** verify isolated business logic: use cases, mappers, validators, pure
   extensions and ViewModels with their collaborators replaced by fakes.
2. **Integration tests** verify interactions between layers: Room DAOs, offline-first
   repositories, ViewModels wired with real use cases and repositories through Hilt.
3. **UI tests** verify what the user observes and does: each UI state is rendered
   correctly and each interaction calls the right callback.
4. **Do not duplicate assertions across layers.** A price calculation is asserted in the
   use case test; the UI test only checks that the screen shows the value it receives.
   Repeat a check in another layer only when it verifies a different responsibility.
5. **Test observable behavior**, not implementation details: emitted states, returned
   values, persisted data, rendered nodes, invoked callbacks. Verify calls with mocks
   only when the interaction itself is the behavior (for example, "invalid input never
   reaches the repository").
6. **Deterministic and independent.** Every test builds its own state, runs in any order
   and never depends on the network, real time, the locale or a previous test.
7. **Use the simplest test that proves the behavior.** Prefer a JVM unit test over an
   instrumented test, a fake over a mock, a `Content` test over a full-app test.
8. **No unnecessary abstractions or dependencies.** Add a builder, fake or library only
   when several tests need it or the platform does not cover the need.
9. **Never test an API endpoint.** A Retrofit interface, its path and HTTP method, the
   base URL, OkHttp and the serialization library contain no logic of yours: do not test
   them, with MockWebServer or otherwise. Test the logic that uses the response instead:
   the mapper (missing, malformed or unknown fields) and the repository's error handling
   with a fake API. See
   [references/integration-tests.md](references/integration-tests.md#api-endpoints-do-not-test-them).
10. **Fakes only in unit tests.** Integration tests and flow tests through the real
    activity use the real implementations of the app's classes (repositories, data
    sources, use cases). They replace only what is outside the app: the server with
    MockWebServer, the database with in-memory Room and time with a fixed `Clock`. If a
    test needs a fake of an app class, it is a unit test.

## Choosing the Test Type

| What you are testing | Test type | Source set | Main tools |
|----------------------|-----------|------------|------------|
| Use case, validator, mapper, pure extension | Unit | `src/test` | JUnit, builders, fakes |
| ViewModel state and events | Unit | `src/test` | `MainDispatcherRule`, fakes, Turbine |
| Mapping a response (DTO or raw JSON) to domain models | Unit | `src/test` | JUnit, inline JSON, fixtures in `src/test/resources` |
| Repository error handling over a remote API | Unit | `src/test` | Fake API implementation |
| API endpoint (Retrofit interface, path, method, client) | **Not tested** | — | No logic of yours: test the mapper and repository instead |
| Room DAO | Integration | `src/androidTest` | In-memory Room, Turbine |
| Repository with network + database | Integration | `src/androidTest` | Hilt, `@TestInstallIn`, MockWebServer, in-memory Room |
| ViewModel with real use cases and repositories | Integration | `src/androidTest` | Hilt, MockWebServer, `MainDispatcherRule` |
| One screen's rendering and callbacks | UI | `src/androidTest` (or `src/test` with Robolectric if the project already uses it) | `createAndroidComposeRule<ComponentActivity>()`, `XxxContent` |
| Activity, navigation, back stack, recreation | UI / flow | `src/androidTest` | `createAndroidComposeRule<MainActivity>()`, Hilt, MockWebServer |

Follow the project's existing choices (source sets, Robolectric, JUnit version). Use
`testing-setup` when the infrastructure itself is missing.

## Independence from Real Services

Tests must never call the real API or assert on content the backend can change.

- **Unit tests:** replace repositories with in-memory fakes. Never instantiate Retrofit.
- **Remote data:** never test the endpoint itself (Testing Standards, rule 9). Feed the
  mapper inline JSON for small cases and JSON files from test resources
  (`src/test/resources`) or assets (`src/androidTest/assets`) for full payloads. Saved
  real responses are good fixtures: copy them into the test sources.
- **Instrumented tests:** replace the network and data modules with `@TestInstallIn`
  modules that point Retrofit to MockWebServer and the database to in-memory Room.
  Never bind fake repositories: fakes are only for unit tests (rule 10).
- **Time:** inject a `Clock` and use a fake with a fixed `Instant`. Never assert against
  `Instant.now()` or `System.currentTimeMillis()`. See [Time: Clock in core](#time-clock-in-core).
- **Backend content in assertions:** the expected value always comes from the fixture
  the test supplied (`product.name`, `CONFIG.rules.first().text`,
  `state.passwordErrors`), never from a literal copied from a real response. If the
  backend changes, only the fixture is out of date; the test keeps verifying behavior.

## Test Data: Builders, Mothers and Sample States

- **Builders** create domain objects with valid defaults; each test overrides only what
  matters to it. Do not build entities ad hoc in tests.
- **Object mothers** name meaningful, reusable examples (`ProductMother.coffee()`).
- **UI state mothers / sample states** build ready-to-render `UiState`s for Compose tests
  and previews. A debug-source-set `XxxSampleStates` object can serve both.
- **Entity builders** for Room live next to the DAO tests (`androidTest`).
- Put helpers used by both JVM and instrumented tests in a `src/sharedTest/java` source
  set added to `test` and `androidTest`, instead of duplicating them.

```kotlin
class ProductBuilder {
    private var id = "product-1"
    private var price = 10.0
    private var stock = 10

    fun withId(id: String) = apply { this.id = id }
    fun withPrice(price: Double) = apply { this.price = price }
    fun withStock(stock: Int) = apply { this.stock = stock }

    fun build() = Product(id = id, price = price, stock = stock)
}

fun product(block: ProductBuilder.() -> Unit = {}) = ProductBuilder().apply(block).build()

// In a test: only the relevant fields are explicit.
val product = product { withStock(2) }
```

See [references/unit-and-viewmodel-tests.md](references/unit-and-viewmodel-tests.md).

## Test Doubles

| Double | Use it when | Example |
|--------|-------------|---------|
| **Fake** (default) | A collaborator is used by several tests and has state. In-memory implementation of the real interface with setters, backed by `MutableStateFlow`. | `FakeProductRepository.setProducts(...)` |
| **Stub** | One edge case needs a fixed answer, such as a failure. | `FailingProductRepositoryStub(exception)` |
| **Mock** (MockK) | The interaction is the behavior: a call must happen exactly once or never. | `coVerify(exactly = 0) { repository.addToCart(any(), any()) }` |
| **Controllable fake** | The test must observe intermediate states (loading) and decide when the response arrives. | A fake whose requests complete a `CompletableDeferred` when the test says so. |

- **Fakes, stubs and mocks are only for unit tests.** Keep them in `src/test/.../core/fakes/`.
- Do not mock types you own just to return data: a fake is shorter and reusable.
- Do not mock data classes, DTOs or the class under test.
- Integration and flow tests use neither mocks nor fakes; if you need one, it is a unit test.

## Time: Clock in core

Code that reads the current time always gets it from a `Clock` created in `core`. If the
project does not have it, create these three files before writing the test; never call
`Instant.now()`, `System.currentTimeMillis()` or `LocalDate.now()` in production code.

| File | Source set | Role |
|------|------------|------|
| `core/domain/util/Clock.kt` | `main` | Interface used by use cases, repositories and ViewModels. |
| `core/data/util/SystemClock.kt` | `main` | Real implementation, bound to `Clock` in the app's DI module. |
| `core/fakes/FakeSystemClock.kt` | `test` | Fake for unit tests, starts at a fixed `Instant`. |

```kotlin
// main: core/domain/util/Clock.kt
interface Clock {
    fun now(): Instant
}

// main: core/data/util/SystemClock.kt
class SystemClock @Inject constructor() : Clock {
    override fun now(): Instant = Instant.now()
}

// main: di/DataModule.kt (Hilt)
@Provides
@Singleton
fun provideClock(systemClock: SystemClock): Clock {
    return systemClock
}

// test: core/fakes/FakeSystemClock.kt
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

- The app always gets `SystemClock` through `Clock`; classes depend on the interface, never
  on `SystemClock`.
- Unit tests always pass a `FakeSystemClock`; never a `SystemClock` or a mocked `Clock`.
- `FakeSystemClock` starts at a fixed `Instant`, never at `Instant.now()`.
- Adapt the package to the project's `core` module or package, and the binding to its DI
  framework (Koin: `single<Clock> { SystemClock() }`).

## Coroutines and Flows

- Replace `Dispatchers.Main` with a shared `MainDispatcherRule` and run the test with its
  scheduler, so ViewModel coroutines and the test share virtual time:

```kotlin
@get:Rule
val mainDispatcherRule = MainDispatcherRule()

@Test
fun `given products when initialized then emits success state`() =
    runTest(mainDispatcherRule.scheduler) { ... }
```

- Inject dispatchers (`DispatchersProvider` or a `CoroutineDispatcher` parameter) instead
  of hardcoding `Dispatchers.IO`, and pass the test dispatcher in tests.
- `runTest` skips `delay`; use `advanceTimeBy`/`advanceUntilIdle` for time-based logic.
- Test Flows and `StateFlow`s with **Turbine** (`test { awaitItem() }`). End with
  `cancelAndIgnoreRemainingEvents()` when the flow keeps emitting.
- When intermediate states are not part of the assertion (integration tests), wait for the
  state you need with an `awaitStateMatching { predicate }` helper instead of counting
  `awaitItem()` calls; fail fast if an unexpected error state appears.
- Never use `Thread.sleep` or `runBlocking` inside tests to wait for coroutines.

## Hilt Testing

- Custom `HiltTestRunner` that returns `HiltTestApplication`, declared in
  `testInstrumentationRunner`.
- Test classes use `@HiltAndroidTest`, `HiltAndroidRule` and `hilt.inject()` in `@Before`.
- Replace production modules with `@TestInstallIn(components = [...], replaces = [...])`:
  network → MockWebServer, database → in-memory Room. Repositories stay real.
- **Rule order matters:** `MockWebServerRule` (`order = 0`) starts the server and publishes
  its URL before `HiltAndroidRule` (`order = 1`) builds the graph; `MainDispatcherRule`
  goes last. With `createAndroidComposeRule<MainActivity>()`, Hilt must be ready before
  the activity starts.
- Reset shared state in `@Before` (`database.clearAllTables()`, clear DataStore) so tests
  stay independent.

See [references/integration-tests.md](references/integration-tests.md).

## Compose UI Tests

- **Test the stateless `XxxContent(uiState, callbacks)`**, not the stateful `XxxScreen`
  that obtains the ViewModel. The ViewModel is covered by its own tests.
- Use `createAndroidComposeRule<ComponentActivity>()` (needs
  `debugImplementation(ui-test-manifest)`) so the test can read string resources.
- Wrap the content in a `createXxxScreen(uiState = default, onX = {})` helper with
  default callbacks; each test passes only what it checks.
- Feed states from UI state mothers or sample states.
- **Find nodes the way users and accessibility services do:**
  1. Text and content descriptions **read from string resources**
     (`activity.getString(R.string.retry)`), never hardcoded.
  2. Values that come from data (names, prices, server texts) are **read from the
     fixture** the test rendered (`coffee().name`), never repeated as literals.
  3. `Modifier.testTag` for nodes without unique semantics (loading indicators,
     containers, repeated list items). Keep tags in one object in `main`
     (`UiTestTag`), with functions for dynamic tags (`productListItem(id)`).
- Assert semantics (`assertIsDisplayed`, `assertIsEnabled`, `assertIsSelected`,
  `assertIsOn`, heading, error, live region) rather than visual details.
- Capture callbacks in local variables and assert on them.
- Rely on Compose synchronization; use `waitUntil` or `mainClock` only when needed.
- **One interaction per test**, except in flow tests that verify a journey.

See [references/compose-ui-tests.md](references/compose-ui-tests.md).

## User-Facing Texts Come from String Resources

Never hardcode in a test a text the app takes from `res/values/strings.xml` (labels,
buttons, titles, errors, content descriptions, formatted strings). Read it from the
resource so the test checks what the app really shows and does not break when copy or
locale changes.

```kotlin
// One helper in the instrumented test source set, reused everywhere.
fun string(@StringRes id: Int, vararg formatArgs: Any): String =
    InstrumentationRegistry.getInstrumentation().targetContext.getString(id, *formatArgs)
```

- With `createAndroidComposeRule<...>()` you can also use `composeRule.activity.getString`.
- Formatted strings: pass the arguments (`string(R.string.min_required, 3)`), never the
  formatted text.
- Texts shared by several test classes go in one object of the test source set.
- Literals are allowed only for data the test supplies itself: typed input and the
  definition of fixtures. Assertions read the value back from the fixture.

## Navigation and Lifecycle

The reference project does not cover these yet; the following are recommended patterns.

- Test navigation through the real activity (`createAndroidComposeRule<MainActivity>()`)
  with the real data layer and MockWebServer: tap the action, assert the destination is displayed and the previous
  one is gone, then `Espresso.pressBackUnconditionally()` and assert where back goes.
- Deep links: unit-test the parser (pure function); test the back stack it builds with an
  instrumented test that launches the activity with the intent.
- Configuration changes: `composeRule.activityRule.scenario.recreate()` and assert that the
  form, selection and loaded data survive without repeating requests.
- Background: `scenario.moveToState(Lifecycle.State.CREATED)` then `RESUMED`.
- Process death and saved state: unit-test `SavedStateHandle` restoration in the
  ViewModel.

See [references/compose-ui-tests.md](references/compose-ui-tests.md#navigation-and-lifecycle).

## Naming and Organization

- Test files mirror the production package: `src/test/.../cart/domain/usecase/AddToCartUseCaseTest.kt`.
- One test class per production class; suffix `Test`. Integration tests of a ViewModel
  use `XxxViewModelIntegrationTest`.
- **JVM tests** (`src/test`): backtick names in Given/When/Then form:
  ``fun `given expired promotion when invoke then discount is zero`()``
- **Instrumented tests** (`src/androidTest`): `givenX_whenY_thenZ` in camelCase, because
  method names with spaces are not supported on Android before API 30.
- Body structured as Given / When / Then (comments optional when the blocks are obvious).
- One behavior per test. Several assertions are fine when they describe that behavior.
- Shared helpers: `core/fakes`, `core/builders`, `core/mothers`, `core/mockwebserver`,
  `core/utils` inside the test source sets.

## Checklist

Before considering a test done:

- [ ] It is the simplest test type that proves the behavior, in the right source set.
- [ ] It does not depend on the network, real time, locale, order or another test.
- [ ] Time comes from the `Clock` in core: `SystemClock` in the app, `FakeSystemClock` in unit tests.
- [ ] Remote data comes from fakes, fixtures or MockWebServer — never the real API.
- [ ] It does not test an API endpoint, Retrofit, OkHttp or the serialization library.
- [ ] Expected values come from the fixture or from string resources, not copied literals.
- [ ] Test data is built with builders, mothers or sample states.
- [ ] Fakes are preferred; mocks only verify meaningful interactions.
- [ ] Fakes and mocks appear only in unit tests; integration and flow tests use real implementations.
- [ ] Coroutines use `MainDispatcherRule` + `runTest(scheduler)`; Flows use Turbine; no sleeps.
- [ ] Compose tests target `XxxContent` and find nodes by semantics, resources or test tags.
- [ ] Assertions are not duplicated from another layer.
- [ ] The name states Given / When / Then and follows the source-set convention.
- [ ] The new test fails when the behavior breaks (checked by watching it fail).

## Running Tests

```bash
./gradlew testDebugUnitTest                                   # all JVM tests
./gradlew :app:testDebugUnitTest --tests "com.example.cart.domain.usecase.AddToCartUseCaseTest"
./gradlew connectedDebugAndroidTest                           # instrumented (device/emulator)
./gradlew :app:connectedDebugAndroidTest \
  -Pandroid.testInstrumentationRunnerArguments.class=com.example.settings.SettingsScreenTest
```

## Troubleshooting

- **Flaky Flow assertions:** wait for the expected state with a predicate instead of a
  fixed number of `awaitItem()` calls; check that the test uses the rule's scheduler.
- **Fails only in CI:** look for real time, timezone, locale or test-order dependencies.
- **Hilt test uses the production URL or database:** check `@TestInstallIn` and rule order.
- **`Space characters in SimpleName` build error:** an instrumented test uses a backtick
  name with spaces; rename it to `givenX_whenY_thenZ`.
- **MockK cannot mock a final class:** prefer a fake of the interface instead.
