---
name: mobiai-write-tests
description: Use when the user asks to write tests for existing mobile code, or after applying a fix that needs regression tests. Covers choosing the right test type and writing deterministic tests that follow the project's conventions.
license: MIT
compatibility: [claude-code, cursor, copilot, codex]
platforms: [android, ios, kmp, flutter, react-native]
---

# Write Tests

Write tests that cover a bug fix or new feature, following the project's existing patterns and platform conventions.

## When to Use

- After applying a fix, to prevent regression
- User asks to add tests for specific code
- As part of the `mobiai-fix-issue` pipeline

**Note**: If you're implementing a new feature or fix from scratch, consider using `mobiai-mobile-tdd` instead — it enforces writing tests FIRST (Red-Green-Refactor). This skill is for adding tests to existing code.

**Platform guides**: this skill is the workflow. For *how* to write the tests, load the platform skill too — on Android, `mobiai-android-testing` (test types, fixtures, fakes, coroutines, Hilt, Compose, naming, checklist); on iOS, `mobiai-ios-testing`.

## Testing Principles

Apply these on every platform:

1. **Unit tests** verify isolated business logic.
2. **Integration tests** verify interactions between application layers.
3. **UI tests** verify observable user interactions and screen behavior.
4. **Don't duplicate assertions across layers** unless they verify different responsibilities.
5. **Test observable behavior** (results, emitted states, rendered UI, callbacks), not implementation details.
6. **Deterministic and independent**: no real network, real time, locale or test-order dependencies. Remote data comes from fakes, mocks, local servers or versioned fixtures — never from the live API or dynamic backend content.
7. **Use the simplest appropriate test**: unit before integration before UI; fake before mock.
8. **No unnecessary abstractions or dependencies**: add a builder, fake or library only when several tests need it.
9. **Never test an API endpoint**: the endpoint declaration (path, method, base URL), the HTTP client and the serialization library have no logic of yours. Test the code that uses the response instead: the mapper and the repository's error handling with a fake API.
10. **Fakes only in unit tests**: integration and flow tests use the real implementations of the app's classes and replace only what is outside the app (local server, in-memory database, fixed clock). If a test needs a fake of an app class, it is a unit test.

## Pre-flight: check the Brain for relevant patterns

Standalone invocations only — **skip this section when called from `mobiai-fix-issue` or `mobiai-mobile-tdd`**, which run their own pre-flight or wrap this skill mid-flow.

If `<repo>/.mobiai/brain/config.json` exists, do a quick review pass before designing the test cases. A known workaround in the same area might shape what's worth asserting (the test should verify the workaround still works, not assume the fix is upstream).

**Preferred — MCP tool** (when `mobiai-brain` MCP server is registered):

Invoke `mobile_review` with default args. Focus on entries whose `platform` matches the project's platform and whose `area` overlaps with the system under test (datastore, networking, lifecycle, etc.). Run `mobile_scan` first if you don't already know the project's platform.

**Fallback — CLI**:

```bash
mobiai brain review --no-fail
```

If 1+ overdue entries match, **mention them to the user** before Step 1:

> "Heads up — there are N overdue workaround(s) in <platform>/<area> that may shape what these tests need to cover: <title>. I'll proceed; let me know if you want to look at those first."

Then continue with Step 1. Skip silently when:

- The brain isn't initialized.
- No overdue entries match the area / platform of the code under test.

## Pre-flight: check the Graph for code structure

Standalone invocations only — **skip this section when called from `mobiai-fix-issue` or `mobiai-mobile-tdd`**, which run their own Graph pre-flight or wrap this skill mid-flow.

The Graph helps locate the system under test, its callers, and nearby existing tests — useful before Step 1 (Understand What to Test) and Step 2 (Find Existing Test Patterns).

**If `<repo>/.mobiai/graph/index.json` exists**:

```bash
# Freshness — if "hace Xd" with X ≥ 1, suggest refresh (don't auto-run):
mobiai graph status

# Locate the symbol being tested:
mobiai graph search <ClassOrFunctionUnderTest>

# See how it's used in the codebase (informs which test cases matter):
mobiai graph callers <ClassOrFunctionUnderTest>

# Find existing test classes nearby (informs patterns and naming):
mobiai graph search Test --kind class --limit 20
```

The callers list reveals which call sites depend on the behavior — those are the cases worth covering. The existing-test search shows the project's actual test conventions (framework, naming, location).

If the index is ≥1 day old:

> "El índice del Graph es de hace Xd. Si querés resultados frescos, corré `mobiai graph init`."

Don't run `init` autonomously.

**If `.mobiai/graph/index.json` does not exist** and the project has `.kt` or `.swift` files:

> "No veo el índice del Graph. Generalo con `mobiai graph init` y arranco — sin él tengo que descubrir las convenciones de tests grepeando."

Don't run `init` autonomously.

**Skip silently when**:

- The project has no Kotlin/Swift files (Flutter or RN-only).
- You're testing pure Dart / JS / TS code (Graph doesn't index those in V1).

## Workflow

### Step 1: Understand What to Test

1. **Read the changed files** to understand what was fixed or added
2. **Identify the testable unit** — the method, class, or behavior that changed
3. **Define test cases**:
   - The specific behavior that was broken and is now fixed
   - Edge cases related to the change
   - Boundary conditions (null inputs, empty collections, max values)
   - Error, empty and loading states when the change affects them
4. **Choose the layer and test type** for each case — the lowest layer where the behavior is observable:

   | Behavior | Test type |
   |----------|-----------|
   | Rule, calculation, validation, mapping | Unit test of the use case / validator / mapper |
   | State or event exposed to the UI | Unit test of the ViewModel with fakes |
   | Parsing a response into domain models | Unit test of the mapper (inline JSON or saved fixtures) |
   | Repository error handling over a remote API | Unit test of the repository with a fake API |
   | Persistence, cache, offline-first | Integration test (in-memory database, local server; no fakes) |
   | API endpoint itself (path, method, HTTP client) | **Do not test** — no logic of yours |
   | What a screen shows for a state, what a tap does | UI test of the stateless screen content |
   | Navigation, back stack, recreation, deep links | UI flow test with the real activity and a local server (no fakes) |

   Cover each behavior once, in its layer. A UI test checks that a value is shown, not how it was calculated.

### Step 2: Find Existing Test Patterns

Before writing tests, find and read existing tests in the project:

Search for existing test files near the changed code:
- Use the Glob tool with patterns like `**/test/**/*Test*` or `**/*_test.*`
- Or use Grep to search for test classes: `class.*Test` in test directories

Read existing tests to understand:
- Which test framework is used
- Naming conventions
- Mocking approach (fakes, stubs or mocks) and where test doubles live
- How test data is built (builders, object mothers, sample states, JSON fixtures)
- How dependencies are set up (DI test modules, rules and their order)
- Where test files are located relative to source files

### Step 3: Write Tests

Follow the project's existing patterns. If no patterns exist, follow the platform skill (`mobiai-android-testing` on Android) and the platform defaults below.

- Reuse existing builders, fakes and helpers before creating new ones.
- Expected values come from the fixture the test supplied or from the app's resources — never from literals copied from the backend or from `strings.xml`.
- Structure each test as Given / When / Then and name it after the behavior.

### Step 4: Run Tests

Run the test suite to verify:
- Your new tests pass
- Existing tests still pass (no regressions from the fix)

If tests fail, fix them. If existing tests fail and your fix caused the regression, fix that too.

Make sure each new test can fail: temporarily break the behavior (or check it against the code before the fix) and watch the test fail for the expected reason.

Before finishing, check:

- [ ] Each behavior is tested once, in the lowest layer where it is observable.
- [ ] No test depends on the real API, real time, locale or another test.
- [ ] Test data comes from builders, mothers, sample states or versioned fixtures.
- [ ] No user-facing or backend text is hardcoded in assertions.
- [ ] Names and locations follow the project's conventions.
- [ ] New and existing tests pass.

### Step 5: Capture in MobiAI Brain (if worth remembering)

Once tests pass, check whether `<repo>/.mobiai/brain/config.json` exists. If it does NOT, skip this step silently — not every project uses Brain.

If it does, decide whether this test is a **reusable pattern** worth saving as a `testing_pattern` entry. A test is worth saving when it captures a non-obvious mobile-specific gotcha — async/lifecycle timing, platform quirks, flaky-test workarounds, fixture patterns. Skip when the test is a routine assertion on business logic.

When it's worth saving, **propose** the save to the user first (one-line confirmation). Never invoke silently.

**Preferred — MCP tool** (if your client has the `mobiai-brain` MCP server registered, you'll see this tool in your toolbox):

Invoke `mobile_save_testing` with:

- `title`: short pattern name, e.g. `"DataStore clear waits for empty emission"`
- `platform`: `android | ios | shared | kmp | flutter | react-native`
- `area`: free-form, e.g. `"datastore" | "coroutines" | "xctest" | "maestro"`
- `files`: array of repo-relative paths (test + system-under-test)
- `body`: Markdown with `### Problem` / `### Solution` / `### Example` (omit `### Example` when the language doesn't fit)

**Fallback — CLI** (if MCP isn't configured):

```bash
mobiai brain save testing \
  --title "<short pattern name, e.g. 'DataStore clear waits for empty emission'>" \
  --platform <android|ios|shared|kmp|flutter|react-native> \
  --area <free-form, e.g. datastore | coroutines | xctest | maestro> \
  --files "<test_file>,<sut_file>" \
  --body "### Problem
What goes wrong without this pattern (race, leak, false pass, etc.).

### Solution
The pattern itself, in one paragraph.

### Example
\`\`\`kotlin
// minimal code snippet
\`\`\`"
```

Skip the body's `### Example` block on languages that don't fit. The fewer placeholders, the better — concrete pattern in the user's own words beats a generic template.

Two more cases (details in the `mobiai-brain` skill):

- **Writing the test taught you how the server or an SDK behaves** (a response shape, an error code, a timing guarantee) that the code doesn't show — propose a separate `knowledge` note (`mobile_save_knowledge` / `mobiai brain save knowledge`).
- **Save refuses because a similar note exists** — ask the user whether to edit that note's file, replace it (`supersedes` / `--supersedes <id>`), or save a separate note (`new: true` / `--new`).

## Platform Conventions

### Android (Kotlin)

Use the `mobiai-android-testing` skill: it holds the Android conventions, examples and checklist. Summary:

- **Frameworks**: JUnit 4, `kotlinx-coroutines-test`, Turbine for Flows, MockK only for interaction checks, MockWebServer only to feed repository integration tests (never to test an endpoint), Compose UI Test for screens, Hilt testing for instrumented tests.
- **Location**: mirror the production package. JVM tests in `app/src/test/`, instrumented tests in `app/src/androidTest/`, helpers shared by both in `app/src/sharedTest/` when the project uses it.
- **Naming**: JVM tests use backtick Given/When/Then names; instrumented tests use `givenX_whenY_thenZ` (method names with spaces are not supported on Android before API 30).

```kotlin
@Test
fun `given expired promotion when invoke then discount is zero`() = runTest { ... }

@Test
fun givenLoadingState_whenRendered_thenShowsProgress() { ... }
```

- **Test doubles** (unit tests only): in-memory fakes of repository interfaces by default; stubs for single edge cases; mocks only when the interaction is the behavior.
- **Coroutines**: `MainDispatcherRule` + `runTest(mainDispatcherRule.scheduler)`; never `Thread.sleep`.
- **Time**: a `Clock` interface in `core` (create it if missing); the app binds `SystemClock` to it and unit tests use `FakeSystemClock` from `core/fakes` with a fixed `Instant`. Never `Instant.now()` in production code or tests.
- **UI**: test the stateless `XxxContent`; read texts from string resources and values from fixtures; use test tags only for nodes without unique semantics.

**Run tests**:
```bash
./gradlew test<Flavor>DebugUnitTest --no-daemon
./gradlew connectedDebugAndroidTest   # instrumented, needs a device or emulator
```

### iOS (Swift)

**Default framework**: XCTest

**Test location**: Inside the test target
- Source: `MyApp/Feature/MyClass.swift`
- Test: `MyAppTests/Feature/MyClassTests.swift`

**Naming**: `test` prefix + descriptive name
```swift
func testCalculateTotal_returnsZero_whenCartIsEmpty() { ... }
func testFormatPrice_throws_whenAmountIsNegative() { ... }
```

**Run tests**:
```bash
xcodebuild test -scheme <scheme> -destination 'platform=iOS Simulator,name=iPhone 15' -quiet
```

### Flutter (Dart)

**Default framework**: `flutter_test`

**Test location**: `test/` directory mirroring `lib/`
- Source: `lib/feature/my_class.dart`
- Test: `test/feature/my_class_test.dart`

**Naming**: `test()` with descriptive strings
```dart
test('calculateTotal returns zero when cart is empty', () { ... });
group('formatPrice', () {
  test('throws when amount is negative', () { ... });
});
```

**Run tests**:
```bash
flutter test
```

### React Native (TypeScript/JavaScript)

**Default framework**: Jest

**Test location**: `__tests__/` directory or co-located `.test.ts` files

**Naming**: `describe` + `it` blocks
```typescript
describe('calculateTotal', () => {
  it('returns zero when cart is empty', () => { ... });
});
```

**Run tests**:
```bash
npx jest
```

### KMP (Kotlin Multiplatform)

**Test location**: `shared/src/commonTest/kotlin/` for shared code

**Run tests**:
```bash
./gradlew :shared:testDebugUnitTest  # Android target
./gradlew :shared:iosSimulatorArm64Test  # iOS target
```

## When Tests Are Not Possible

Set `testsWritten=false` if:
- The fix is in tightly coupled UI code with no way to unit test without massive refactoring
- The fix is a configuration change (manifest, plist, build file)
- The fix is purely a resource change (strings, layouts, assets)

Always explain why tests couldn't be written.
