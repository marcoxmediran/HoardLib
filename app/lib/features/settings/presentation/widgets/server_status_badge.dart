import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:hoardlib/features/settings/presentation/widgets/settings_dialog.dart';
import 'package:hoardlib/features/settings/providers/settings_providers.dart';

/// Displays an interactive badge indicating server connectivity status and pending syncs.
class ServerStatusBadge extends ConsumerWidget {
  const ServerStatusBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusAsync = ref.watch(serverStatusProvider);
    final pendingChanges = ref.watch(pendingListenedChangesProvider);

    final statusWidget = statusAsync.when(
      data: (isOnline) {
        return InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => SettingsDialog.show(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isOnline ? Colors.greenAccent : Colors.redAccent,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  isOnline ? 'Online' : 'Offline',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: isOnline
                        ? (Theme.of(context).brightness == Brightness.dark
                              ? Colors.greenAccent
                              : Colors.green.shade800)
                        : Colors.redAccent,
                  ),
                ),
              ],
            ),
          ),
        );
      },
      loading: () => const SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
      error: (_, _) => InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => SettingsDialog.show(context),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 14,
                color: Colors.orangeAccent,
              ),
              SizedBox(width: 4),
              Text(
                'Disconnected',
                style: TextStyle(fontSize: 12, color: Colors.orangeAccent),
              ),
            ],
          ),
        ),
      ),
    );

    if (pendingChanges.isEmpty) {
      return statusWidget;
    }

    final pendingCount = pendingChanges.length;
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message: '$pendingCount pending sync — tap to sync',
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              ref
                  .read(pendingListenedChangesProvider.notifier)
                  .syncPendingChanges();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_upload_outlined,
                    size: 14,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$pendingCount',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        statusWidget,
      ],
    );
  }
}
