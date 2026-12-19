import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/providers/audio_providers.dart';

void main() {
  const baseTrack = Track(
    id: 1,
    title: 'Opening',
    trackNumber: 1,
    fileSizeBytes: 1024,
    extension: 'flac',
    streamUrl: '/api/tracks/1/stream',
  );

  const baseAlbum = Album(
    id: 42,
    title: 'Test Album',
    year: 2024,
    listened: false,
    hasCover: true,
    coverUrl: '/api/albums/42/cover',
    downloadUrl: '/api/albums/42/download',
    artistName: 'Test Artist',
    artistId: 7,
    tracks: [baseTrack],
  );

  test('CurrentAlbumNotifier notifies on same-ID metadata changes and skips equal updates', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    var notifications = 0;
    container.listen<Album?>(
      currentAlbumProvider,
      (prev, next) => notifications++,
    );

    final notifier = container.read(currentAlbumProvider.notifier);

    notifier.setAlbum(baseAlbum);
    expect(notifications, 1);

    // Equal copy with same fields should not notify.
    notifier.setAlbum(baseAlbum.copyWith(tracks: [baseTrack.copyWith()]));
    expect(notifications, 1);

    // Same album ID with updated metadata must notify.
    notifier.setAlbum(baseAlbum.copyWith(listened: true));
    expect(notifications, 2);

    notifier.setAlbum(baseAlbum.copyWith(listened: true, isDownloaded: true));
    expect(notifications, 3);

    notifier.setAlbum(
      baseAlbum.copyWith(
        listened: true,
        isDownloaded: true,
        localCoverPath: '/tmp/cover.jpg',
      ),
    );
    expect(notifications, 4);

    notifier.setAlbum(
      baseAlbum.copyWith(
        listened: true,
        isDownloaded: true,
        localCoverPath: '/tmp/cover.jpg',
        tracks: [baseTrack.copyWith(localFilePath: '/tmp/1.flac')],
      ),
    );
    expect(notifications, 5);
  });

  test('PlaybackQueuesNotifier notifies on same-ID album metadata changes and skips equal updates', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    var notifications = 0;
    container.listen(playbackQueuesProvider, (prev, next) => notifications++);

    final notifier = container.read(playbackQueuesProvider.notifier);

    notifier.upsertAndActivate(album: baseAlbum, trackIndex: 0);
    expect(notifications, 1);

    // Re-upserting an equal album at the same index should not notify.
    notifier.upsertAndActivate(
      album: baseAlbum.copyWith(tracks: [baseTrack.copyWith()]),
      trackIndex: 0,
    );
    expect(notifications, 1);

    // Updating album metadata for the same ID must notify listeners.
    notifier.upsertAndActivate(
      album: baseAlbum.copyWith(
        listened: true,
        isDownloaded: true,
        localCoverPath: '/tmp/cover.jpg',
      ),
      trackIndex: 0,
    );
    expect(notifications, 2);
    expect(
      container.read(playbackQueuesProvider).activeQueue?.album.isDownloaded,
      isTrue,
    );

    notifier.upsertAndActivate(
      album: baseAlbum.copyWith(
        listened: true,
        isDownloaded: true,
        localCoverPath: '/tmp/cover.jpg',
        tracks: [baseTrack.copyWith(localFilePath: '/tmp/1.flac')],
      ),
      trackIndex: 0,
    );
    expect(notifications, 3);
    expect(
      container
          .read(playbackQueuesProvider)
          .activeQueue
          ?.album
          .tracks
          .single
          .localFilePath,
      '/tmp/1.flac',
    );
  });
}
