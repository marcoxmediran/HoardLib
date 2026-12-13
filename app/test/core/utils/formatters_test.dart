import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/utils/formatters.dart';

void main() {
  group('Formatters Unit Tests', () {
    test('formatDuration handles hours, minutes, and seconds', () {
      expect(Formatters.formatDuration(null), '0:00');
      expect(Formatters.formatDuration(Duration.zero), '0:00');
      expect(Formatters.formatDuration(const Duration(seconds: 45)), '0:45');
      expect(
        Formatters.formatDuration(const Duration(minutes: 3, seconds: 24)),
        '3:24',
      );
      expect(
        Formatters.formatDuration(
          const Duration(hours: 1, minutes: 12, seconds: 5),
        ),
        '1:12:05',
      );
    });

    test('formatBytes formats bytes to human readable string', () {
      expect(Formatters.formatBytes(0), '0 B');
      expect(Formatters.formatBytes(1024), '1.0 KB');
      expect(Formatters.formatBytes(5242880), '5.0 MB');
      expect(Formatters.formatBytes(1073741824), '1.0 GB');
    });

    test('formatTrackNumber pads 2 digits', () {
      expect(Formatters.formatTrackNumber(null), '');
      expect(Formatters.formatTrackNumber(1), '01');
      expect(Formatters.formatTrackNumber(12), '12');
    });

    test('formatListeningTime formats durations concisely', () {
      expect(Formatters.formatListeningTime(Duration.zero), '0m');
      expect(
        Formatters.formatListeningTime(const Duration(seconds: 42)),
        '42s',
      );
      expect(
        Formatters.formatListeningTime(const Duration(minutes: 24)),
        '24m',
      );
      expect(Formatters.formatListeningTime(const Duration(hours: 2)), '2h');
      expect(
        Formatters.formatListeningTime(const Duration(hours: 12, minutes: 35)),
        '12h 35m',
      );
    });
  });
}
