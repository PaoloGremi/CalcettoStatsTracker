# AGENTS.md

This file provides guidance to agents when working with code in this repository.

## Stack
Flutter/Dart app (no web backend). Local storage: **Hive** (no SQLite, no Firebase). State: **Provider** for reactive UI, **get_it** for DI wiring. Tests: `flutter_test` + `mocktail`.

## Commands
```bash
flutter test                                      # all tests
flutter test test/core/error/result_test.dart    # single file
flutter test --name "success carries the value"  # single test by name
flutter analyze                                   # lint
dart run build_runner build --delete-conflicting-outputs  # regenerate Hive adapters (*.g.dart)
```

## Architecture: dual-layer split (partial migration)
- **`lib/features/players/`** — fully migrated to Clean Architecture: `domain/entities`, `domain/usecases`, `domain/repositories`, `data/` (datasource + mapper + repository), `presentation/controllers + pages`.
- **`lib/screens/` + `lib/services/DataService`** — legacy layer, still in use for matches/fields/stats. Not yet migrated.
- These two layers coexist intentionally. Do not collapse them.
- **`lib/features/trainings/`** — personal training log (running/walking/technical/mixed/swimming; walking has its own records and never counts toward run records — use `TrainingType.countsAsRun`; swimming records only a duration — use `hasDistance`/`hasDuration`/`hasTechnical`, never compare against a single type), also Clean Architecture. Unlike players it has **no link to `DataService`**: the repository writes straight to `HiveBoxes.trainingsBox`. Stats live in the pure `TrainingStats` class; `TrainingsController` is a get_it factory (the home screen owns one, shared with the + sheet and `TrainingsPage`).
  - Optional run/walk data live in `RunDetails` (nullable Hive fields 8–17, extra CSV columns: append new ones at the end, older files must still import). `kmPaces` holds seconds **per km** for each of `stretchLengths(distanceKm)`; when present, `runSeconds` is always their sum (`Training.normalized()`).
- **`lib/features/calendar/`** — calendar of matches + trainings (year picker, 12 months scrolled vertically, fixed day panel at the bottom), opened from the home player card. `ActivityCalendar` (pure) groups by day and keeps only the main player's matches; `ActivityCalendarPage` takes matches as a list (home wraps it in `Consumer<DataService>`) and reuses the home `TrainingsController`. Separate from the legacy match-only `CalendarMatchScreen` reached from history.

## Annual goals
- [`AnnualGoals`](lib/services/annual_goals.dart) (pure) is the only place that counts and compares annual goals; home, settings and the post-match message all use it. Only matches/trainings dated in the given year count, and MVPs come from the matches, never from the career `mvpCount`.
- Targets are stored per year in SharedPreferences (`goal_<year>_<kind>`) via `AnnualGoalTargets`; the old keys without a year are read as 2026.
- After saving a match call `announceMatchGoals`; after trainings, home compares the totals before/after the page it opened. Pass `today` in tests.

## Critical coupling: `PlayerRepositoryImpl` must delegate writes to `DataService`
Mutations (`add`/`update`/`delete`) in [`PlayerRepositoryImpl`](lib/features/players/data/repositories/player_repository_impl.dart) call `DataService` instead of writing directly to the Hive box. `DataService` is the sole source of `notifyListeners()` for players — bypassing it silently breaks reactivity in un-migrated screens.

`deletePlayer` in `DataService` also does referential cleanup (removes player from match rosters, votes, goals). Reimplementing delete in the repository without calling `DataService.deletePlayer` would leave orphaned references.

`deleteField` rewrites `fieldLocation` of that field's matches from the id to the field's **name**. So `fieldLocation` is an id, a free label or `'Other'`: show it with `matchLocationLabel`, and never blank it just because no field has that id (`EditMatchScreen` keeps it on save).

## Input checks
- Impossible data blocks the save with an error next to the field; merely odd data goes through [`confirmDoubts`](lib/widgets/confirm_doubts.dart), one dialog listing every doubt. Rules are pure: [`MatchChecks`](lib/services/match_checks.dart) for matches, `validateTraining` (errors) and `trainingDoubtsOf` (doubts) for trainings. Pass the record before the edit as `old`: only what changed is questioned. CSV import never applies doubts.
- Never compare goals with the score team by team: own goals and players switching sides are normal.
- When a roster changes, votes/comments/goals go through `MatchChecks.onlyRoster`. An award whose value is not in the original roster (old free-text names) must survive an edit: `AwardDropdown.former`.
- A player without a vote has no entry in `votes`; never save a default one.

## CSV backup
- `BackupKind` ([`backup_csv.dart`](lib/services/backup_csv.dart)) lists the files in restore order and recognises them **by header, never by name**: keep the first columns as they are and append new ones at the end, older files must still import.
- [`BackupImporter.read`](lib/services/backup_import.dart) only builds a `BackupPlan` (shown for confirmation); `apply` is the only step that writes. An unreadable row goes in `problems`: never replace it with a default (e.g. today's date). Restoring players or matches recounts awards and career goals from the matches.
- Profile and annual goals go through the key whitelist in `BackupSettings`; the OpenAI key must never be exported. Photos are not in the backup, only their path.
- On web there are no file paths: read `bytes`, and export with a download. On iPad sharing needs `sharePositionOrigin`.

## AI coach chat
- [`coach_chat.dart`](lib/services/coach_chat.dart) (pure) holds the prompt (`buildCoachPrompt`) and reads the replies (`parseCoachReply`). The default answer is plain text; a chart only when the user explicitly asks. Never add an unconditional "only JSON" line to the prompt: the model applies it to every answer.
- The model does not always respect the format: show only what `parseCoachReply` returns, also while streaming (`streaming: true`), never the raw reply. An unreadable value makes the chart fail with a notice, it is never replaced.
- [`coach_data.dart`](lib/services/coach_data.dart) (pure) decides what the model receives. Totals are computed there with `PlayerStatsSummary`, `AnnualGoals` and `TrainingStats`, so they match the other screens: do not leave counting to the model. Leave a missing value out, never send a zero for it. Explain every new key in the prompt legend. Photos and birth date are never sent.
- Charts go back in the history as words (`CoachChart.describe()`), not as JSON and not as an empty message.

## AI news ticker (home)
- [`match_news.dart`](lib/services/match_news.dart) (pure) builds the prompt from `Leaderboard`, never from a slice of `getAllPlayers()` (Hive order is arbitrary). Match comments and trainings are not sent here, only to the coach. The RSS news show first; the AI titles are added when they arrive.

## Error handling pattern
Operations that can fail return `Result<T>` (a custom sealed class in [`lib/core/error/result.dart`](lib/core/error/result.dart)), not exceptions or `Either`. Use `.fold(onSuccess, onFailure)` to consume. Do not throw across layer boundaries — catch at the repository boundary and wrap in `CacheFailure`/`NetworkFailure`/`ValidationFailure`.

## DI: `get_it` + `Provider` coexist by design
- `get_it` (`getIt`) wires data/domain dependencies (repository, usecases, `PlayersController`).
- `Provider` handles UI-reactive state (`DataService`, `PlayersController` at page scope).
- `PlayersController` is registered as **factory** (not singleton) — each page gets its own instance.
- `DataService` is a **lazy singleton** in both `get_it` and `Provider` (same instance, accessed via `getIt<DataService>()`).

## Hive model rules
- Hive typeIds in use: 0 `PlayerModel`, 1 `MatchModel`, 2 `FieldModel`, 3 `TrainingModel` (generated adapter, registered in `main()` before `HiveBoxes.init()`). `TrainingModel` stores enums by `.name`, never by index.
- `PlayerModel` uses `@HiveType(typeId: 0)` with `@HiveField` annotations; the `.g.dart` adapter is generated — never hand-write it.
- `HiveMigrationService.migratePlayersIfNeeded()` must be called in `main()` **after** `Hive.initFlutter()` and **before** `HiveBoxes.init()` — it registers `PlayerModelAdapter`. `HiveBoxes.init()` must not register it again.
- In tests requiring Hive: use `Hive.init(tempDir.path)` with a temp dir, register adapters manually, assign `HiveBoxes.*Box` directly, and call `Hive.deleteFromDisk()` in `tearDown`.

## Testing conventions
- **Use fakes** (hand-written `implements`) for domain usecase tests; **use `mocktail`** for controller/presentation tests.
- Fake implementations live in `test/…/fake_*.dart` alongside the tests that use them.
- `getIt` must be reset in `tearDown(() async { await getIt.reset(); })` in any test that calls `setupServiceLocator()`.
- Widget tests wrap the widget in `MaterialApp` + `ChangeNotifierProvider<T>.value(value: controller, ...)`.

## Theme (light/dark)
- `AppTheme` colors are **static getters**, not `const`: they read `AppTheme.isLight`, toggled by `ThemeController` (persisted in SharedPreferences, loaded in `main()`). Never wrap them in `const` and never use them as default parameter values — use a nullable param + `?? AppTheme.x` in `build`.
- On a theme change `CalcettoApp` marks the whole element tree dirty, so widgets reading `AppTheme.*` update without `Theme.of`. A `CustomPainter` that reads `AppTheme.*` must include the theme in `shouldRepaint`.
- Prefer `AppTheme` tokens over hardcoded `Colors.white`/`Color(0xFF1x1x1x)` on normal surfaces; hardcoded colors are fine on photos, the pitch, and self-styled sections (newspaper cards, AI coach).

## Seasonal decorations
- [`resolveSeasonalTheme`](lib/core/util/seasonal_theme.dart) picks the season by date (Christmas is Dec 1 – Jan 6, except New Year on Dec 31 – Jan 1); `SeasonalOverlay` draws it on the splash and, `compact`, over the stadium box in home. The on/off switch is `ThemeController.decorations`.
- Scenes in `seasonal_painters.dart` are vector-only: **no emoji in a `CustomPainter`**, on web their font loads after the text is laid out and black boxes remain. Motion must be a continuous function of `time`.
- Splash and home call [`resolveFestiveEvent`](lib/services/festive_event.dart), not `resolveSeasonalTheme`: it puts the personal events first (main player's birthday, then the anniversary of their first match) and carries the home greeting text. `SeasonalTheme.index` seeds the scenes: add new values at the end.
- To check a date use `debugToday` on `SplashScreen`/`HomeScreen`; to check another season use `debugForceTheme` on `SplashScreen`/`HomeScreen`.

## Utilities
- [`resolvePlayerName(id)`](lib/core/util/player_lookup.dart) — resolves player name from Hive by id with a fallback; use this everywhere instead of inline `HiveBoxes.playersBox.get(id)?.name` lookups.
- [`lib/data/player_icons.dart`](lib/data/player_icons.dart) — canonical list of available player icon names.
