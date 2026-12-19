import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/downloads/services/download_service.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:shared_preferences/shared_preferences.dart';

Track _makeTrack({
  required int id,
  required String title,
  int? trackNumber,
  String extension = 'flac',
}) {
  return Track(
    id: id,
    title: title,
    trackNumber: trackNumber,
    fileSizeBytes: 1024,
    extension: extension,
    streamUrl: '/api/tracks/$id/stream',
  );
}

void main() {
  group('DownloadService.matchExtractedFilesToTracks', () {
    test('matches all-Japanese track titles to their respective files', () {
      final tracks = [
        _makeTrack(id: 1, title: 'ナチュラル・ウーマン', trackNumber: 1),
        _makeTrack(id: 2, title: 'まわれまわれ', trackNumber: 2),
        _makeTrack(id: 3, title: '東京スナイパー', trackNumber: 3),
      ];
      final extractedFiles = {
        '01. ナチュラル・ウーマン.flac': '/tmp/tracks/01. ナチュラル・ウーマン.flac',
        '02. まわれまわれ.flac': '/tmp/tracks/02. まわれまわれ.flac',
        '03. 東京スナイパー.flac': '/tmp/tracks/03. 東京スナイパー.flac',
      };

      final matched = DownloadService.matchExtractedFilesToTracks(
        tracks,
        extractedFiles,
      );

      expect(matched[0].localFilePath, '/tmp/tracks/01. ナチュラル・ウーマン.flac');
      expect(matched[1].localFilePath, '/tmp/tracks/02. まわれまわれ.flac');
      expect(matched[2].localFilePath, '/tmp/tracks/03. 東京スナイパー.flac');
    });

    test('matches Japanese artist - title format filenames', () {
      final tracks = [
        _makeTrack(id: 1, title: 'ナチュラル・ウーマン', trackNumber: 1),
        _makeTrack(id: 2, title: 'タイムマシーン・ラヴ', trackNumber: 2),
      ];
      final extractedFiles = {
        '01 流線形と比屋定篤子 - ナチュラル・ウーマン.flac':
            '/tmp/tracks/01 流線形と比屋定篤子 - ナチュラル・ウーマン.flac',
        '02 流線形と比屋定篤子 - タイムマシーン・ラヴ.flac':
            '/tmp/tracks/02 流線形と比屋定篤子 - タイムマシーン・ラヴ.flac',
      };

      final matched = DownloadService.matchExtractedFilesToTracks(
        tracks,
        extractedFiles,
      );

      expect(
        matched[0].localFilePath,
        '/tmp/tracks/01 流線形と比屋定篤子 - ナチュラル・ウーマン.flac',
      );
      expect(
        matched[1].localFilePath,
        '/tmp/tracks/02 流線形と比屋定篤子 - タイムマシーン・ラヴ.flac',
      );
    });

    test(
      'avoids empty-string collision for symbol/punctuation-only titles',
      () {
        final tracks = [
          _makeTrack(id: 1, title: '???', trackNumber: 1, extension: 'mp3'),
          _makeTrack(id: 2, title: '...', trackNumber: 2, extension: 'mp3'),
        ];
        final extractedFiles = {
          '01. ???.mp3': '/tmp/tracks/01. ???.mp3',
          '02. ....mp3': '/tmp/tracks/02. ....mp3',
        };

        final matched = DownloadService.matchExtractedFilesToTracks(
          tracks,
          extractedFiles,
        );

        expect(matched[0].localFilePath, '/tmp/tracks/01. ???.mp3');
        expect(matched[1].localFilePath, '/tmp/tracks/02. ....mp3');
      },
    );

    test(
      'handles duplicate track numbers with distinct titles (multi-disc)',
      () {
        final tracks = [
          _makeTrack(id: 1, title: '春の風', trackNumber: 1),
          _makeTrack(id: 2, title: '夏の夜', trackNumber: 2),
          _makeTrack(id: 3, title: 'Disc 2 Opening', trackNumber: 1),
          _makeTrack(id: 4, title: '冬の朝', trackNumber: 2),
        ];
        final extractedFiles = {
          'Disc 1/01. 春の風.flac': '/tmp/tracks/Disc 1/01. 春の風.flac',
          'Disc 1/02. 夏の夜.flac': '/tmp/tracks/Disc 1/02. 夏の夜.flac',
          'Disc 2/01. Disc 2 Opening.flac':
              '/tmp/tracks/Disc 2/01. Disc 2 Opening.flac',
          'Disc 2/02. 冬の朝.flac': '/tmp/tracks/Disc 2/02. 冬の朝.flac',
        };

        final matched = DownloadService.matchExtractedFilesToTracks(
          tracks,
          extractedFiles,
        );

        expect(matched[0].localFilePath, '/tmp/tracks/Disc 1/01. 春の風.flac');
        expect(matched[1].localFilePath, '/tmp/tracks/Disc 1/02. 夏の夜.flac');
        expect(
          matched[2].localFilePath,
          '/tmp/tracks/Disc 2/01. Disc 2 Opening.flac',
        );
        expect(matched[3].localFilePath, '/tmp/tracks/Disc 2/02. 冬の朝.flac');
      },
    );

    test('matches non-padded track numbers accurately', () {
      final tracks = [
        _makeTrack(id: 1, title: 'Song A', trackNumber: 1, extension: 'mp3'),
        _makeTrack(id: 2, title: 'Song B', trackNumber: 2, extension: 'mp3'),
        _makeTrack(id: 10, title: 'Song J', trackNumber: 10, extension: 'mp3'),
      ];
      final extractedFiles = {
        '1. Song A.mp3': '/tmp/tracks/1. Song A.mp3',
        '2. Song B.mp3': '/tmp/tracks/2. Song B.mp3',
        '10. Song J.mp3': '/tmp/tracks/10. Song J.mp3',
      };

      final matched = DownloadService.matchExtractedFilesToTracks(
        tracks,
        extractedFiles,
      );

      expect(matched[0].localFilePath, '/tmp/tracks/1. Song A.mp3');
      expect(matched[1].localFilePath, '/tmp/tracks/2. Song B.mp3');
      expect(matched[2].localFilePath, '/tmp/tracks/10. Song J.mp3');
    });

    test('does not let substring title collision steal exact track match', () {
      final tracks = [
        _makeTrack(id: 1, title: 'Intro', trackNumber: 1),
        _makeTrack(id: 2, title: 'Intro (Reprise)', trackNumber: 2),
      ];
      final extractedFiles = {
        '02. Intro (Reprise).flac': '/tmp/tracks/02. Intro (Reprise).flac',
        '01. Intro.flac': '/tmp/tracks/01. Intro.flac',
      };

      final matched = DownloadService.matchExtractedFilesToTracks(
        tracks,
        extractedFiles,
      );

      expect(matched[0].localFilePath, '/tmp/tracks/01. Intro.flac');
      expect(matched[1].localFilePath, '/tmp/tracks/02. Intro (Reprise).flac');
    });

    test('falls back to Unicode-safe title matching without track numbers and never matches empty normalized title', () {
      final tracks = [
        _makeTrack(id: 1, title: '!!!', trackNumber: null),
        _makeTrack(id: 2, title: '夜のドライブ', trackNumber: null),
        _makeTrack(id: 3, title: '朝焼け', trackNumber: null),
      ];
      final extractedFiles = {
        '朝焼け.flac': '/tmp/tracks/朝焼け.flac',
        '夜のドライブ.flac': '/tmp/tracks/夜のドライブ.flac',
        'ボーナス.flac': '/tmp/tracks/ボーナス.flac',
      };

      final matched = DownloadService.matchExtractedFilesToTracks(
        tracks,
        extractedFiles,
      );

      expect(matched[1].localFilePath, '/tmp/tracks/夜のドライブ.flac');
      expect(matched[2].localFilePath, '/tmp/tracks/朝焼け.flac');
      // Empty normalized title ('!!!') should not steal '夜のドライブ' or '朝焼け';
      // it only receives the remaining unused file via positional fallback.
      expect(matched[0].localFilePath, '/tmp/tracks/ボーナス.flac');
    });

    test('excludes cover files from track matching', () {
      final tracks = [
        _makeTrack(id: 1, title: 'Cover', trackNumber: 1),
        _makeTrack(id: 2, title: 'Second Track', trackNumber: 2),
      ];
      final extractedFiles = {
        'cover.jpg': '/tmp/cover.jpg',
        'album/cover.webp': '/tmp/album/cover.webp',
        'COVER.PNG': '/tmp/COVER.PNG',
        '01. Cover.flac': '/tmp/tracks/01. Cover.flac',
        '02. Second Track.flac': '/tmp/tracks/02. Second Track.flac',
      };

      final matched = DownloadService.matchExtractedFilesToTracks(
        tracks,
        extractedFiles,
      );

      expect(matched[0].localFilePath, '/tmp/tracks/01. Cover.flac');
      expect(matched[1].localFilePath, '/tmp/tracks/02. Second Track.flac');
    });
  });

  group('DownloadService.updateDownloadedAlbumListened', () {
    const album = Album(
      id: 42,
      title: 'Test Album',
      year: 2024,
      listened: false,
      hasCover: false,
      coverUrl: '',
      downloadUrl: '/albums/42/download',
      artistName: 'Test Artist',
      artistId: 1,
      isDownloaded: true,
    );

    test('updates listened status and returns true when changed', () async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyDownloadedAlbums: jsonEncode([album.toJson()]),
      });
      final prefs = await SharedPreferences.getInstance();
      final service = DownloadService(StorageService(prefs));

      final changed = await service.updateDownloadedAlbumListened(42, true);

      expect(changed, isTrue);
      expect(service.getDownloadedAlbums().single.listened, isTrue);
    });

    test(
      'returns false when album is missing or status is unchanged',
      () async {
        SharedPreferences.setMockInitialValues({
          AppConstants.keyDownloadedAlbums: jsonEncode([album.toJson()]),
        });
        final prefs = await SharedPreferences.getInstance();
        final service = DownloadService(StorageService(prefs));

        expect(await service.updateDownloadedAlbumListened(999, true), isFalse);
        expect(await service.updateDownloadedAlbumListened(42, false), isFalse);
        expect(service.getDownloadedAlbums().single.listened, isFalse);
      },
    );
  });
}
