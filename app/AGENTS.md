# HoardLib Flutter App — Agent Guide

## Project Overview
HoardLib is a Flutter client for browsing a self-hosted music library, managing an unlistened album backlog, downloading/extracting album zip archives for offline playback, tracking local listening statistics (Recap), and streaming or playing audio via native Android Media3 (`ExoPlayer`, `MediaSessionService`, and `org.jellyfin.media3:media3-ffmpeg-decoder`).

## Environment & Commands
- **SDK**: Dart `^3.13.0` (Flutter `3.47.2+`)
- **State Management**: `flutter_riverpod` (`^3.5.0`)
- **Key Dependencies**: `dio`, `archive`, `path_provider`, `shared_preferences`, `cached_network_image`, `intl`, `audio_metadata_reader`, AndroidX Media3 (`1.9.0`) + `media3-ffmpeg-decoder` (`1.9.0+1`)

Common commands (run from `app/`):
```bash
flutter pub get
dart format lib test
flutter analyze
flutter test
```

## Architecture (Feature-First)
The project follows a **feature-first** structure under `lib/`:

- `lib/core/` — Shared app-wide infrastructure (`constants/`, `network/`, `storage/`, `story/`, `theme/`, `utils/`, `widgets/`).
  - **Dependency rule**: `core/` must never import from `features/`.
- `lib/features/` — Self-contained feature modules:
  - `library/` — `models/`, `data/` (`LibraryRepository`), `providers/`, `presentation/screens/`, `presentation/widgets/`
  - `downloads/` — `models/`, `services/` (`DownloadService`), `providers/`, `presentation/screens/`, `presentation/widgets/`
  - `player/` — `services/` (`AudioPlayerService`), `providers/`, `presentation/screens/`, `presentation/widgets/`
  - `settings/` — `providers/`, `presentation/widgets/`
  - `shell/` — `presentation/` (`MainShellScreen`)
  - `stats/` — `models/`, `services/` (`ListeningHistoryStore`, `PlaybackTracker`, `StatsAggregator`), `providers/`, `presentation/screens/`, `presentation/widgets/`
- `test/` — Mirrors `lib/` (`test/core/...`, `test/features/...`).

## Code Conventions & Dart 3.13 Idioms
- **Static Analysis** (`analysis_options.yaml`):
  - Strict type checks are enabled: `strict-casts`, `strict-inference`, `strict-raw-types`.
  - Lints enforced: `always_use_package_imports` (always use `package:hoardlib/...`, never relative imports), `prefer_single_quotes`, `use_super_parameters`.
- **Dart 3.13 Syntax**:
  - Use `class const` primary constructors for immutable models (e.g., `Album`, `Artist`, `Track`, `ScanSummary`, `DownloadItem`) and primary constructors for single-dependency repositories/services.
  - Prefer Dart 3 pattern matching, `switch` expressions, and null-aware collection elements (`'key': ?value`).
- **State & UI**:
  - Use Riverpod providers (`Provider`, `NotifierProvider`, `AsyncNotifierProvider`, `FutureProvider.autoDispose`, `StreamProvider.autoDispose`) and `ConsumerWidget` / `ConsumerStatefulWidget`.
  - Reuse shared UI components such as `AlbumCoverImage` (`package:hoardlib/core/widgets/album_cover_image.dart`) instead of duplicating local-file/network cover-art logic.

## Testing Guidelines
- Mirror `lib/` directory paths in `test/`.
- For widget tests, mock preferences via `SharedPreferences.setMockInitialValues({})` and override `storageServiceProvider` and network-backed providers inside `ProviderScope`.
- Always run `dart format lib test`, `flutter analyze`, and `flutter test` after making changes.

## Project Skills & Git
- Project-specific Flutter and Dart skills are located in `.agents/skills/`.
- Format commit messages using **Conventional Commits**: `<type>(<optional scope>): <description>` (e.g., `feat(library): ...`, `fix(downloads): ...`, `refactor(app): ...`).
