# HoardLib

A self-hosted music streaming and backlog tracker for my local music library, built with a Spring Boot backend and a Flutter mobile app.

## Screenshots

<table align="center">
  <tr>
    <td align="center">
      <img src="docs/images/library_screen.png" width="250" alt="Library Screen" />
      <br /><sub><b>Library</b></sub>
    </td>
    <td align="center">
      <img src="docs/images/album_screen.png" width="250" alt="Album Detail Screen" />
      <br /><sub><b>Album Detail</b></sub>
    </td>
    <td align="center">
      <img src="docs/images/artist_screen.png" width="250" alt="Artist Detail Screen" />
      <br /><sub><b>Artist Detail</b></sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="docs/images/player_screen.png" width="250" alt="Player Screen" />
      <br /><sub><b>Now Playing</b></sub>
    </td>
    <td align="center">
      <img src="docs/images/lyrics_screen.png" width="250" alt="Synced Lyrics" />
      <br /><sub><b>Synced Lyrics</b></sub>
    </td>
    <td align="center">
      <img src="docs/images/queues_screen.png" width="250" alt="Open Queues" />
      <br /><sub><b>Multiple Queues</b></sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="docs/images/random_album_screen.png" width="250" alt="Random Album Picker" />
      <br /><sub><b>Random Album Picker</b></sub>
    </td>
    <td align="center">
      <img src="docs/images/share_song_screen.png" width="250" alt="Share Song Story" />
      <br /><sub><b>Share Song Story</b></sub>
    </td>
    <td align="center">
      <img src="docs/images/share_recap_screen.png" width="250" alt="Share Recap Story" />
      <br /><sub><b>Share Recap Story</b></sub>
    </td>
  </tr>
</table>

## Features

- **Backlog tracking & discovery**: Filter by listened/unlistened albums (persisted across sessions), mark albums as listened (staged offline and synced automatically when reconnected), and roll a random unlistened album with the **Surprise Me** picker across Library, Offline, and Artist views.
- **Library browsing**: Full-bleed hero Album and Artist detail screens with cached artist photos from Deezer, grid/list layouts, sorting (title, artist, year, album/unlistened counts), search, and auto-hiding alphabetical/year scrubbing.
- **Player & playback persistence**: Persistent mini player dock across nested tabs, swipe-artwork track skipping, tappable album/artist navigation, and automatic save/restore of your active queue, track, position, shuffle, and repeat state across app restarts.
- **Multiple queues & embedded lyrics**: Keep multiple independent album queues open with per-queue position, shuffle, and repeat state, plus tap-to-seek synced lyrics (with auto-scroll) and plain-text lyrics inside the player sheet.
- **Listening statistics & Recap**: On-device listening history across offline and streamed playback (with compilation-aware artist attribution), sortable by plays or listening time across Last 7 Days, Last 30 Days, 3/6 Months, This Year, Last Year, All Time, and custom date ranges — featuring Deezer artist photos and JSONL backup export/import (merge or replace).
- **Story sharing**: Export 9:16 (`1080×1920`) story cards for the currently playing song (album-art adaptive swirly shader backdrop) or your listening Recap (Editorial and Detailed layouts with dynamic artwork palette and curated light/dark presets).
- **Audio streaming & offline downloads**: Streams MP3, FLAC, M4A/AAC, OGG, OPUS, and WAV with full HTTP Range seeking, or downloads albums as uncompressed ZIPs extracted on-device for offline playback.
- **Hi-res playback & Android widgets**: Native Android Media3 (`ExoPlayer`, `MediaSessionService`, and `media3-ffmpeg-decoder`) supporting hi-res/24-bit FLAC, lock-screen controls, live audio output detection (speaker, Bluetooth, wired, HDMI, USB DAC) with a tappable Audio Details sheet (sample rate, bit depth, bitrate), and 4×1, 4×2, and 2×2 Android home screen widgets.
- **Library indexing & configurable server**: Scans artist folders, album release years/dates, track numbers, track artists, and local cover art; switch between localhost, Android emulator (`10.0.2.2:8080`), or LAN server URLs in-app.

## Tech Stack

| Layer | Stack |
|---|---|
| **Backend (`/server`)** | Java 21, Spring Boot 4, Spring Data JPA, Hibernate, SQLite |
| **Mobile (`/app`)** | Flutter (Dart 3), Riverpod 3, Android Media3 (`ExoPlayer` / `MediaSession` + FFmpeg decoder), Dio, `archive` |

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

Requires **Flutter SDK** (`>= 3.47.2`, Dart `^3.13.0`).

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
