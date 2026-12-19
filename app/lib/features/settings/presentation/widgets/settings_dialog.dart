import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/core/constants/app_constants.dart';
import 'package:hoardlib/core/utils/error_formatter.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/features/downloads/providers/downloads_providers.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';
import 'package:hoardlib/features/stats/models/play_event.dart';
import 'package:hoardlib/features/stats/providers/stats_providers.dart';
import 'package:hoardlib/features/stats/services/listening_history_store.dart';

/// Modal bottom sheet for server configuration, library scans, theme, and storage info.
class SettingsDialog extends ConsumerStatefulWidget {
  const SettingsDialog({super.key});

  /// Opens [SettingsDialog] as a modal bottom sheet.
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const SettingsDialog(),
    );
  }

  @override
  ConsumerState<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends ConsumerState<SettingsDialog> {
  late final TextEditingController _urlController;
  bool _testingConnection = false;
  bool? _connectionSuccess;
  String? _testMessage;
  bool _isTransferringHistory = false;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: ref.read(serverUrlProvider));
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _testingConnection = true;
      _connectionSuccess = null;
      _testMessage = null;
    });

    final currentUrl = _urlController.text.trim();
    await ref.read(serverUrlProvider.notifier).setUrl(currentUrl);

    final isOk = await ref.read(apiClientProvider).checkConnection();

    setState(() {
      _testingConnection = false;
      _connectionSuccess = isOk;
      _testMessage = isOk
          ? 'Connected successfully to HoardLib Server!'
          : 'Unable to reach server. Check URL and network.';
    });

    ref.read(libraryNotifierProvider.notifier).refreshLibrary();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeMode = ref.watch(themeModeProvider);
    final storageUsageAsync = ref.watch(storageUsageProvider);
    final libraryState = ref.watch(libraryNotifierProvider);
    final listeningHistoryAsync = ref.watch(listeningHistoryProvider);
    final pendingChanges = ref.watch(pendingListenedChangesProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Settings & Server'),
            centerTitle: true,
            automaticallyImplyLeading: false,
            actions: [
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          body: ListView(
            controller: scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            children: [
              Text(
                'SERVER CONFIGURATION',
                style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _urlController,
                decoration: InputDecoration(
                  labelText: 'HoardLib Server Base URL',
                  hintText: AppConstants.defaultServerUrl,
                  prefixIcon: const Icon(Icons.dns_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.check_rounded),
                    tooltip: 'Save URL',
                    onPressed: () async {
                      await ref
                          .read(serverUrlProvider.notifier)
                          .setUrl(_urlController.text);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Server URL updated')),
                        );
                      }
                      ref
                          .read(libraryNotifierProvider.notifier)
                          .refreshLibrary();
                    },
                  ),
                ),
                keyboardType: TextInputType.url,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _testingConnection ? null : _testConnection,
                icon: _testingConnection
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.network_check_rounded),
                label: Text(
                  _testingConnection ? 'Testing...' : 'Test Connection',
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (_testMessage != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (_connectionSuccess ?? false)
                        ? Colors.green.withValues(alpha: 0.15)
                        : Colors.red.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (_connectionSuccess ?? false)
                          ? Colors.green
                          : Colors.red,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        (_connectionSuccess ?? false)
                            ? Icons.check_circle_rounded
                            : Icons.error_outline_rounded,
                        color: (_connectionSuccess ?? false)
                            ? Colors.green
                            : Colors.red,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _testMessage!,
                          style: TextStyle(
                            fontSize: 13,
                            color: (_connectionSuccess ?? false)
                                ? Colors.green
                                : Colors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const Divider(height: 36),
              Text(
                'LIBRARY MANAGEMENT',
                style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                color: theme.colorScheme.surfaceContainerHigh,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: theme.colorScheme.primaryContainer,
                            ),
                            child: Icon(
                              Icons.radar_rounded,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'On-Demand Library Scan',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Scans your music directory, indexes new albums & tracks, and refreshes metadata.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: libraryState.isLoading
                              ? null
                              : () async {
                                  await ref
                                      .read(libraryNotifierProvider.notifier)
                                      .triggerRescan();
                                  final result = ref.read(
                                    libraryNotifierProvider,
                                  );
                                  result.whenOrNull(
                                    data: (summary) {
                                      if (summary != null && context.mounted) {
                                        showDialog<void>(
                                          context: context,
                                          builder: (_) => AlertDialog(
                                            title: const Text(
                                              'Scan Complete 🎉',
                                            ),
                                            content: Text(
                                              'Scanned ${summary.artistsScanned} artists, '
                                              '${summary.albumsScanned} albums, and '
                                              '${summary.tracksScanned} tracks in '
                                              '${(summary.durationMs / 1000).toStringAsFixed(2)}s.',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(context),
                                                child: const Text('OK'),
                                              ),
                                            ],
                                          ),
                                        );
                                      }
                                    },
                                    error: (err, _) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Scan failed: ${AppErrorFormatter.format(err)}',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                  );
                                },
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: libraryState.isLoading
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                )
                              : const Icon(Icons.sync_rounded),
                          label: Text(
                            libraryState.isLoading
                                ? 'Scanning Library...'
                                : 'Trigger Full Scan',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 36),
              Text(
                'APPEARANCE',
                style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 10),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto_rounded),
                    label: Text('System'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_rounded),
                    label: Text('Light'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_rounded),
                    label: Text('Dark'),
                  ),
                ],
                selected: {themeMode},
                onSelectionChanged: (set) {
                  ref.read(themeModeProvider.notifier).setMode(set.first);
                },
              ),
              const Divider(height: 36),
              Text(
                'STORAGE & OFFLINE CACHE',
                style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.folder_special_rounded),
                title: const Text('Offline Music Cache'),
                subtitle: storageUsageAsync.when(
                  data: (bytes) => Text(
                    '${Formatters.formatBytes(bytes)} used for offline albums',
                  ),
                  loading: () => const Text('Calculating storage...'),
                  error: (_, _) => const Text('Storage info unavailable'),
                ),
              ),
              if (pendingChanges.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.cloud_upload_outlined),
                  title: const Text('Pending Sync'),
                  subtitle: Text(
                    '${pendingChanges.length} album status '
                    '${pendingChanges.length == 1 ? 'change' : 'changes'} waiting to sync',
                  ),
                  trailing: TextButton(
                    onPressed: () async {
                      final synced = await ref
                          .read(pendingListenedChangesProvider.notifier)
                          .syncPendingChanges();
                      if (!context.mounted) return;
                      final remaining = ref
                          .read(pendingListenedChangesProvider)
                          .length;
                      final message = remaining == 0
                          ? 'Synced $synced '
                                '${synced == 1 ? 'change' : 'changes'}'
                          : synced > 0
                          ? 'Synced $synced '
                                '${synced == 1 ? 'change' : 'changes'}, '
                                '$remaining still pending'
                          : 'Unable to reach server. Changes remain staged.';
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(message)));
                    },
                    child: const Text('Sync Now'),
                  ),
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.bar_chart_rounded),
                title: const Text('Listening History'),
                subtitle: listeningHistoryAsync.when(
                  data: (events) {
                    final count = events.length;
                    final label = count == 1 ? 'play' : 'plays';
                    return Text('$count recorded $label');
                  },
                  loading: () => const Text('Loading listening history...'),
                  error: (_, _) => const Text('Listening history unavailable'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed:
                          !_isTransferringHistory &&
                              (listeningHistoryAsync.valueOrNull?.isNotEmpty ??
                                  false)
                          ? () => _exportHistory(
                              context,
                              listeningHistoryAsync.valueOrNull ?? const [],
                            )
                          : null,
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: const Text('Export'),
                    ),
                    OutlinedButton.icon(
                      onPressed: !_isTransferringHistory
                          ? () => _importHistory(
                              context,
                              listeningHistoryAsync.valueOrNull ?? const [],
                            )
                          : null,
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Import'),
                    ),
                    TextButton.icon(
                      onPressed:
                          !_isTransferringHistory &&
                              (listeningHistoryAsync.valueOrNull?.isNotEmpty ??
                                  false)
                          ? () => _confirmClearHistory(context)
                          : null,
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Clear'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _exportHistory(
    BuildContext context,
    List<PlayEvent> events,
  ) async {
    setState(() => _isTransferringHistory = true);
    try {
      final saved = await ref
          .read(listeningHistoryBackupServiceProvider)
          .exportHistory(events);
      if (!saved || !context.mounted) return;
      final label = events.length == 1 ? 'play' : 'plays';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Exported ${events.length} $label')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppErrorFormatter.format(
              e,
              fallback: 'Failed to export listening history.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isTransferringHistory = false);
      }
    }
  }

  Future<void> _importHistory(
    BuildContext context,
    List<PlayEvent> existingEvents,
  ) async {
    setState(() => _isTransferringHistory = true);
    try {
      final raw = await ref
          .read(listeningHistoryBackupServiceProvider)
          .pickImportFileContent();
      if (raw == null) return;

      final parsed = ListeningHistoryStore.parseImportContent(raw);
      if (parsed.events.isEmpty) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No valid listening history entries found in the selected file.',
            ),
          ),
        );
        return;
      }

      if (!context.mounted) return;
      final count = parsed.events.length;
      final playLabel = count == 1 ? 'play' : 'plays';
      final skippedNote = parsed.skippedCount > 0
          ? ' (${parsed.skippedCount} invalid '
                '${parsed.skippedCount == 1 ? 'entry' : 'entries'} skipped)'
          : '';
      final hasExisting = existingEvents.isNotEmpty;

      final action = await showDialog<_ImportHistoryAction>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Import Listening History'),
          content: Text(
            hasExisting
                ? 'Found $count $playLabel$skippedNote. '
                      'Would you like to merge with your existing history or replace it?'
                : 'Found $count $playLabel$skippedNote. Import into your listening history?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            if (hasExisting)
              TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, _ImportHistoryAction.replace),
                child: const Text('Replace'),
              ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                hasExisting
                    ? _ImportHistoryAction.merge
                    : _ImportHistoryAction.replace,
              ),
              child: Text(hasExisting ? 'Merge' : 'Import'),
            ),
          ],
        ),
      );
      if (action == null) return;

      final notifier = ref.read(listeningHistoryProvider.notifier);
      String message;
      switch (action) {
        case _ImportHistoryAction.merge:
          final result = await notifier.mergeImportedEvents(parsed.events);
          final addedLabel = result.addedCount == 1 ? 'play' : 'plays';
          final dupLabel = result.duplicateCount == 1
              ? 'duplicate'
              : 'duplicates';
          final dupNote = result.duplicateCount > 0
              ? ' (${result.duplicateCount} $dupLabel skipped)'
              : '';
          message = 'Imported ${result.addedCount} new $addedLabel$dupNote';
        case _ImportHistoryAction.replace:
          final replacedCount = await notifier.replaceWithImportedEvents(
            parsed.events,
          );
          final replacedLabel = replacedCount == 1 ? 'play' : 'plays';
          message =
              'Replaced listening history with $replacedCount $replacedLabel';
      }

      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppErrorFormatter.format(
              e,
              fallback: 'Failed to import listening history.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isTransferringHistory = false);
      }
    }
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear Listening History?'),
        content: const Text(
          'This will permanently delete all locally recorded listening statistics.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref.read(listeningHistoryProvider.notifier).clearHistory();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listening history cleared')),
      );
    }
  }
}

enum _ImportHistoryAction { merge, replace }
