import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/widgets/alphabetical_scrubber.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/artist.dart';
import 'package:hoardlib/features/library/models/artist_sort.dart';
import 'package:hoardlib/features/library/models/scan_summary.dart';
import 'package:hoardlib/features/library/models/track.dart';

void main() {
  group('Models Serialization Tests', () {
    test('Track model json parsing and serialization', () {
      final json = {
        'id': 1,
        'title': 'Pump Up the Love',
        'trackNumber': 1,
        'fileSizeBytes': 5242880,
        'extension': 'mp3',
        'streamUrl': '/api/tracks/1/stream',
        'artistName': '2 Mello',
        'artistId': 5,
      };

      final track = Track.fromJson(json);
      expect(track.id, 1);
      expect(track.title, 'Pump Up the Love');
      expect(track.trackNumber, 1);
      expect(track.fileSizeBytes, 5242880);
      expect(track.extension, 'mp3');
      expect(track.streamUrl, '/api/tracks/1/stream');
      expect(track.artistName, '2 Mello');
      expect(track.artistId, 5);
      expect(track.resolveArtistName('Fallback'), '2 Mello');

      final serialized = track.toJson();
      expect(serialized['id'], 1);
      expect(serialized['title'], 'Pump Up the Love');
      expect(serialized['artistName'], '2 Mello');
      expect(serialized['artistId'], 5);
    });

    test('Track model parses nested artist and falls back when missing', () {
      final nestedArtistTrack = Track.fromJson({
        'id': 2,
        'title': 'Collab Track',
        'fileSizeBytes': 1024,
        'extension': 'flac',
        'streamUrl': '/api/tracks/2/stream',
        'artist': {'id': 9, 'name': 'Guest Artist'},
      });
      expect(nestedArtistTrack.artistId, 9);
      expect(nestedArtistTrack.artistName, 'Guest Artist');
      expect(
        nestedArtistTrack.resolveArtistName('Album Artist'),
        'Guest Artist',
      );

      final missingArtistTrack = Track.fromJson({
        'id': 3,
        'title': 'Legacy Track',
        'fileSizeBytes': 1024,
        'extension': 'mp3',
        'streamUrl': '/api/tracks/3/stream',
      });
      expect(missingArtistTrack.artistName, isNull);
      expect(
        missingArtistTrack.resolveArtistName('Album Artist'),
        'Album Artist',
      );
    });

    test('Album model json parsing with nested tracks', () {
      final json = {
        'id': 10,
        'title': 'Memories of Tokyo-To',
        'year': 2018,
        'listened': false,
        'hasCover': true,
        'coverUrl': '/api/albums/10/cover',
        'downloadUrl': '/api/albums/10/download',
        'artistName': '2 Mello',
        'artistId': 5,
        'tracks': [
          {
            'id': 101,
            'title': 'Track One',
            'trackNumber': 1,
            'fileSizeBytes': 3000000,
            'extension': 'mp3',
            'streamUrl': '/api/tracks/101/stream',
          },
          {
            'id': 102,
            'title': 'Track Two',
            'trackNumber': 2,
            'fileSizeBytes': 4000000,
            'extension': 'flac',
            'streamUrl': '/api/tracks/102/stream',
          },
        ],
      };

      final album = Album.fromJson(json);
      expect(album.id, 10);
      expect(album.title, 'Memories of Tokyo-To');
      expect(album.year, 2018);
      expect(album.listened, isFalse);
      expect(album.hasCover, isTrue);
      expect(album.tracks.length, 2);
      expect(album.totalSizeBytes, 7000000);
      expect(album.tracks[0].title, 'Track One');
      expect(album.tracks[1].extension, 'flac');
    });

    test('Artist model json parsing with albums', () {
      final json = {
        'id': 5,
        'name': '2 Mello',
        'albums': [
          {
            'id': 10,
            'title': 'Memories of Tokyo-To',
            'year': 2018,
            'listened': true,
            'hasCover': true,
            'coverUrl': '/api/albums/10/cover',
            'downloadUrl': '/api/albums/10/download',
            'artistName': '2 Mello',
            'artistId': 5,
            'tracks': <dynamic>[],
          },
        ],
      };

      final artist = Artist.fromJson(json);
      expect(artist.id, 5);
      expect(artist.name, '2 Mello');
      expect(artist.albums.length, 1);
      expect(artist.albums.first.listened, isTrue);
    });

    test('ScanSummary model json parsing', () {
      final json = {
        'artistsScanned': 120,
        'albumsScanned': 340,
        'tracksScanned': 4120,
        'durationMs': 1450,
        'status': 'SUCCESS',
      };

      final summary = ScanSummary.fromJson(json);
      expect(summary.artistsScanned, 120);
      expect(summary.albumsScanned, 340);
      expect(summary.tracksScanned, 4120);
      expect(summary.durationMs, 1450);
      expect(summary.status, 'SUCCESS');
    });
  });

  group('ArtistSort Tests', () {
    const album1 = Album(
      id: 1,
      title: 'A1',
      listened: true,
      hasCover: false,
      coverUrl: '',
      downloadUrl: '',
      artistName: 'Alpha',
      artistId: 1,
    );
    const album2 = Album(
      id: 2,
      title: 'A2',
      listened: false,
      hasCover: false,
      coverUrl: '',
      downloadUrl: '',
      artistName: 'Beta',
      artistId: 2,
    );
    const album3 = Album(
      id: 3,
      title: 'A3',
      listened: true,
      hasCover: false,
      coverUrl: '',
      downloadUrl: '',
      artistName: 'Gamma',
      artistId: 3,
    );

    const alpha = Artist(id: 1, name: 'Alpha', albums: [album1, album3]);
    const beta = Artist(id: 2, name: 'Beta', albums: [album2]);
    const gamma = Artist(
      id: 3,
      name: 'Gamma',
      albums: [album2, album2, album1],
    );

    test('compare sorts by name, albumCount, and unlistenedCount', () {
      final byName = [gamma, beta, alpha]..sort(ArtistSort.name.compare);
      expect(byName.map((a) => a.name).toList(), ['Alpha', 'Beta', 'Gamma']);
      expect(ArtistSort.name.scrubberMode, ScrubberMode.alphabetical);

      final byAlbums = [beta, alpha, gamma]
        ..sort(ArtistSort.albumCount.compare);
      expect(byAlbums.map((a) => a.name).toList(), ['Gamma', 'Alpha', 'Beta']);
      expect(ArtistSort.albumCount.scrubberMode, ScrubberMode.exact);

      final byUnlistened = [alpha, beta, gamma]
        ..sort(ArtistSort.unlistenedCount.compare);
      expect(byUnlistened.map((a) => a.name).toList(), [
        'Gamma',
        'Beta',
        'Alpha',
      ]);
      expect(ArtistSort.unlistenedCount.scrubberMode, ScrubberMode.exact);
    });

    test('scrubberLabels matches sort mode', () {
      final artists = [gamma, alpha, beta];
      expect(ArtistSort.name.scrubberLabels(artists), [
        'Gamma',
        'Alpha',
        'Beta',
      ]);
      expect(ArtistSort.albumCount.scrubberLabels(artists), ['3', '2', '1']);
      expect(ArtistSort.unlistenedCount.scrubberLabels(artists), [
        '2',
        '0',
        '1',
      ]);
    });
  });

  group('Value Equality Tests', () {
    test('Track equality compares all fields', () {
      const base = Track(
        id: 1,
        title: 'Song',
        trackNumber: 1,
        fileSizeBytes: 1000,
        extension: 'flac',
        streamUrl: '/api/tracks/1/stream',
        localFilePath: '/tmp/song.flac',
        artistName: 'Artist',
        artistId: 7,
      );
      final same = base.copyWith();

      expect(same, equals(base));
      expect(same.hashCode, base.hashCode);
      expect(base.copyWith(title: 'Other'), isNot(equals(base)));
      expect(base.copyWith(trackNumber: 2), isNot(equals(base)));
      expect(base.copyWith(fileSizeBytes: 2000), isNot(equals(base)));
      expect(base.copyWith(extension: 'mp3'), isNot(equals(base)));
      expect(base.copyWith(streamUrl: '/other'), isNot(equals(base)));
      expect(base.copyWith(localFilePath: '/other.flac'), isNot(equals(base)));
      expect(base.copyWith(artistName: 'Other Artist'), isNot(equals(base)));
      expect(base.copyWith(artistId: 8), isNot(equals(base)));
    });

    test('Album equality compares all fields including tracks list', () {
      const trackA = Track(
        id: 1,
        title: 'Track A',
        trackNumber: 1,
        fileSizeBytes: 1000,
        extension: 'flac',
        streamUrl: '/api/tracks/1/stream',
      );
      const base = Album(
        id: 10,
        title: 'Album',
        year: 2024,
        listened: false,
        hasCover: true,
        coverUrl: '/cover',
        downloadUrl: '/download',
        artistName: 'Artist',
        artistId: 5,
        tracks: [trackA],
        localCoverPath: '/tmp/cover.jpg',
        isDownloaded: false,
      );
      final same = base.copyWith(tracks: [trackA.copyWith()]);

      expect(same, equals(base));
      expect(same.hashCode, base.hashCode);
      expect(base.copyWith(listened: true), isNot(equals(base)));
      expect(base.copyWith(isDownloaded: true), isNot(equals(base)));
      expect(
        base.copyWith(localCoverPath: '/other/cover.jpg'),
        isNot(equals(base)),
      );
      expect(
        base.copyWith(tracks: [trackA.copyWith(localFilePath: '/tmp/1.flac')]),
        isNot(equals(base)),
      );
      expect(base.copyWith(title: 'Renamed'), isNot(equals(base)));
      expect(base.copyWith(year: 2025), isNot(equals(base)));
      expect(base.copyWith(hasCover: false), isNot(equals(base)));
      expect(base.copyWith(coverUrl: '/other'), isNot(equals(base)));
      expect(base.copyWith(downloadUrl: '/other'), isNot(equals(base)));
      expect(base.copyWith(artistName: 'Other'), isNot(equals(base)));
      expect(base.copyWith(artistId: 6), isNot(equals(base)));
    });

    test('Artist equality compares id, name, and albums list', () {
      const album = Album(
        id: 1,
        title: 'One',
        listened: false,
        hasCover: false,
        coverUrl: '',
        downloadUrl: '',
        artistName: 'Artist',
        artistId: 1,
      );
      const base = Artist(id: 1, name: 'Artist', albums: [album]);
      final same = base.copyWith(albums: [album.copyWith()]);

      expect(same, equals(base));
      expect(same.hashCode, base.hashCode);
      expect(base.copyWith(name: 'Renamed'), isNot(equals(base)));
      expect(
        base.copyWith(albums: [album.copyWith(listened: true)]),
        isNot(equals(base)),
      );
    });
  });
}
