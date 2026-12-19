# HoardLib

A self-hosted music streaming and backlog tracker for my local music library, built with a Spring Boot backend and a Flutter mobile app.

## Screenshots

<p align="center">
  <img src="docs/images/library_screen.png" width="260" alt="Library Screen" />
  &nbsp;&nbsp;&nbsp;
  <img src="docs/images/player_screen.png" width="260" alt="Player Screen" />
  &nbsp;&nbsp;&nbsp;
  <img src="docs/images/lyrics_screen.png" width="260" alt="Lyrics Screen" />
</p>

<p align="center">
  <img src="docs/images/share_song_screen.png" width="260" alt="Share Song Story" />
  &nbsp;&nbsp;&nbsp;
  <img src="docs/images/share_recap_screen.png" width="260" alt="Share Recap Story" />
</p>

## Features

- **Backlog tracking**: Filter by listened/unlistened albums and mark albums as listened.
- **Listening statistics & Recap**: Tracks both offline and streamed playback locally on-device with total listening time, top artists, top albums, and top tracks filterable across Last 7 Days, Last 30 Days, 3/6 Months, This Year, Last Year, All Time, and custom date ranges.
- **Story sharing**: Export 9:16 (`1080×1920`) story cards for the currently playing song (album-art adaptive dark gradient) or your listening Recap (always-light layout with solid color presets, total minutes, top 3 albums, top 5 artists, and top 5 songs).
- **Audio streaming**: Streams MP3, FLAC, M4A/AAC, OGG, OPUS, and WAV with HTTP Range seeking.
- **Offline downloads**: Streams albums as uncompressed ZIPs and extracts them on-device for offline playback.
- **Background playback**: Lock-screen media controls, notifications, and live audio output details (USB DAC detection, sample rate, and bit depth) via a native Android Media3 (`ExoPlayer` + `MediaSessionService`) engine.
- **Library indexing**: Scans artist folders, album release years/dates, track numbers, and local cover art.
- **Configurable server**: Switch between localhost, Android emulator (`10.0.2.2:8080`), or LAN server URLs in-app.

## Tech Stack

| Layer | Stack |
|---|---|
| **Backend (`/server`)** | Java 21, Spring Boot 4, Spring Data JPA, Hibernate, SQLite |
| **Mobile (`/app`)** | Flutter (Dart 3), Riverpod 3, Android Media3 (`ExoPlayer` / `MediaSession`), Dio, `archive` |

## Expected Music Library Structure

```text
Music/
└── Album Artist/
    └── Album Title (Year)/
        ├── cover.jpg (or .png, .webp, etc.)
        ├── 01 Track Artist - First Track.m4a
        └── 02. Track Artist - Second Track.opus
```

- **Album folder**: `<Album Title> (<Year>)` or `<Album Title> (<YYYYMMDD>)` (year is optional, e.g. compilations).
- **Tracks**: `<Track Number>[.] <Track Artist> - <Track Title>.<ext>` (falls back to `<Track Number>[.] <Track Title>.<ext>` without a track artist; `mp3`, `flac`, `m4a`, `aac`, `ogg`, `opus`, `wav`; UTF-8 names supported).
- **Cover art**: `cover.<ext>` (`jpg`, `jpeg`, `png`, `webp`, `gif`, `bmp`, case-insensitive).

## Getting Started

### 1. Backend (`/server`)

Requires **Java 21+**.

```bash
cd server
cp .env.example .env
```

Edit `.env`:
```properties
MUSIC_LIBRARY_PATH=/path/to/your/music/library
SPRING_DATASOURCE_URL=jdbc:sqlite:music_library.db
```

Run the server (starts on `http://localhost:8080` and runs an initial library scan):
```bash
./gradlew bootRun
```

### 2. Mobile App (`/app`)

Requires **Flutter SDK** (`>= 3.44.0`, Dart `^3.13.0`).

```bash
cd app
flutter pub get
flutter run
```

Use the in-app **Settings** dialog to set your server URL (e.g. `http://10.0.2.2:8080` on Android emulator or `http://<lan-ip>:8080` on a physical device).

## API Endpoints

| Method | Endpoint | Description |
|---|---|---|
| `GET` | `/api/artists` | List artists with albums and track counts |
| `GET` | `/api/artists/{id}` | Get artist details |
| `GET` | `/api/albums` | List albums (`?listened=true\|false`) |
| `GET` | `/api/albums/{id}` | Get album details and tracks |
| `PATCH` | `/api/albums/{id}/listened` | Update album listened state |
| `GET` | `/api/albums/{id}/cover` | Get album cover image |
| `GET` | `/api/albums/{id}/download` | Download album as an uncompressed ZIP |
| `GET` | `/api/tracks/{id}/stream` | Stream track audio with HTTP Range support |
| `POST` | `/api/library/scan` | Trigger a library rescan |

## Testing

```bash
cd server && ./gradlew test
cd app && flutter test
```
