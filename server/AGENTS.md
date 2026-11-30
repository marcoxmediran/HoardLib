# AGENTS.md

Guidance for AI coding agents working in the **HoardLib** server repository.

## Project Overview

- **Application**: HoardLib (`org.mmediran.hoardlib`) — a Spring Boot REST API server for scanning, organizing, streaming, and downloading a local music library.
- **Stack**: Java 21, Spring Boot `4.1.1`, Gradle (`./gradlew`), Spring Web MVC, Spring Data JPA, Hibernate Community Dialects, SQLite (`org.xerial:sqlite-jdbc`).
- **No Lombok**: Domain entities are plain Java POJOs; DTOs are Java `record`s.

## Build, Run & Test

```bash
# Build the project and run tests
./gradlew build

# Run tests only
./gradlew test

# Run the application locally
./gradlew bootRun
```

### Environment Configuration

`src/main/resources/application.properties` imports an optional `.env` file in the project root:

```properties
spring.config.import=optional:file:.env[.properties]
```

Required environment variables (see `.env.example`):
- `MUSIC_LIBRARY_PATH`: Path to the local music library directory.
- `SPRING_DATASOURCE_URL`: SQLite JDBC URL (e.g., `jdbc:sqlite:/path/to/database.db`).

> **Warning (Tests & SQLite)**: `HoardLibApplicationTests` and `HoardLibApiControllerTest` use `@SpringBootTest` without overriding `SPRING_DATASOURCE_URL`, so they load `.env` if present. `HoardLibApiControllerTest` calls `artistRepository.deleteAll()` in `@BeforeEach`. Make sure `SPRING_DATASOURCE_URL` in `.env` does not point to a personal/production database you want to keep before running `./gradlew test`.

## Architecture & Package Layout

Base package: `src/main/java/org/mmediran/hoardlib`

- `HoardLibApplication.java` — Spring Boot entry point.
- `config/` — `WebConfig` (permissive CORS configuration for `/api/**`).
- `controller/` — REST controllers under `/api/*`:
  - `AlbumController` (`/api/albums`)
  - `ArtistController` (`/api/artists`)
  - `LibraryController` (`/api/library`)
  - `TrackController` (`/api/tracks`)
- `domain/` — JPA entities (`Artist`, `Album`, `Track`).
- `dto/` — Immutable Java `record`s with static `fromEntity(...)` mappers (`AlbumDto`, `ArtistDto`, `TrackDto`, `ScanSummaryDto`, `ListenedUpdateRequest`).
- `repository/` — Spring Data JPA repositories (`ArtistRepository`, `AlbumRepository`, `TrackRepository`).
- `service/` — Core business logic:
  - `LibraryScannerService`: Walks `music.library.path` and syncs artists, albums, tracks, and cover art to SQLite.
  - `LibraryService`: Querying and updating library state (e.g., listened status).
  - `AudioStreamService`: HTTP byte-range audio streaming (`ResourceRegion`).
  - `AlbumDownloadService`: Streaming ZIP archive downloads (`StreamingResponseBody`).
- `listener/` — `ApplicationStartupListener` triggers `libraryScannerService.scanLibrary()` on `ApplicationReadyEvent`.

## Code & Style Conventions

- **Dependency Injection**: Use constructor injection in all controllers, services, and listeners. Avoid field `@Autowired` in `src/main`.
- **DTOs**: Return Java `record` DTOs from controllers instead of exposing JPA entities directly. Keep entity-to-DTO mapping in static `fromEntity(...)` methods on the DTOs.
- **UTF-8 Encoding**: `build.gradle` sets `LANG=C.UTF-8` and `LC_ALL=C.UTF-8` for forked Java processes to support non-ASCII artist, album, and track filenames.
- **Secrets & Data**: Never commit `.env` or `.db` files containing personal data.

## Testing Conventions

- JUnit 5 (`useJUnitPlatform()`), AssertJ, and Spring Boot `MockMvc` (`@SpringBootTest`, `@AutoConfigureMockMvc`).
- Use `@TempDir` for temporary audio, cover, and library directory fixtures.

## Git Commit Guidelines

- Use **Conventional Commits**: `<type>(<optional scope>): <description>` (e.g., `feat(api): ...`, `fix(scanner): ...`, `test: ...`, `docs: ...`).
- Keep the subject line concise and imperative.
