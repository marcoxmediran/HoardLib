import 'package:flutter/material.dart';
import 'package:hoardlib/core/widgets/app_error_view.dart';

/// Shared error state shown when the HoardLib server cannot be reached.
class ServerUnreachableView extends StatelessWidget {
  const ServerUnreachableView({super.key, required this.onRetry});

  /// Callback invoked when the user taps the Retry button.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppErrorView(
      icon: Icons.cloud_off_rounded,
      iconColor: Colors.redAccent,
      title: 'Cannot reach HoardLib Server',
      message: 'Check your network and server URL in Settings.',
      actionLabel: 'Retry',
      actionIcon: Icons.refresh_rounded,
      onAction: onRetry,
    );
  }
}
