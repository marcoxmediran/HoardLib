import 'package:flutter/services.dart';
import 'package:hoardlib/features/stats/models/play_event.dart';
import 'package:hoardlib/features/stats/services/listening_history_store.dart';
import 'package:intl/intl.dart';

/// Bridges listening history export/import to the native Android document picker.
class ListeningHistoryBackupService {
  const ListeningHistoryBackupService();

  static const MethodChannel _channel = MethodChannel(
    'com.mmediran.hoardlib/file_io',
  );

  /// Exports [events] as a JSONL file via the platform save dialog.
  ///
  /// Returns `true` if saved, or `false` if the user cancelled the dialog.
  Future<bool> exportHistory(List<PlayEvent> events, {DateTime? now}) async {
    final dateStamp = DateFormat('yyyyMMdd').format(now ?? DateTime.now());
    final fileName = 'hoardlib_listening_history_$dateStamp.jsonl';
    final content = ListeningHistoryStore.encodeJsonl(events);
    final saved = await _channel.invokeMethod<bool>('saveTextFile', {
      'fileName': fileName,
      'content': content,
      'mimeType': 'application/x-ndjson',
    });
    return saved == true;
  }

  /// Opens the platform document picker and returns the selected file's UTF-8 text.
  ///
  /// Returns `null` if the user cancelled the picker.
  Future<String?> pickImportFileContent() {
    return _channel.invokeMethod<String>('pickTextFile');
  }
}
