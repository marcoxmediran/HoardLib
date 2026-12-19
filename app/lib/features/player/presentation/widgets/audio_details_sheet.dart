import 'package:flutter/material.dart';
import 'package:hoardlib/core/utils/formatters.dart';
import 'package:hoardlib/features/library/models/album.dart';
import 'package:hoardlib/features/library/models/track.dart';
import 'package:hoardlib/features/player/models/player_models.dart';

/// Opens a modal bottom sheet displaying audio route and track format details.
Future<void> showAudioDetailsSheet({
  required BuildContext context,
  required AudioOutputStatus outputStatus,
  required Track? track,
  required Album? album,
}) {
  final theme = Theme.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: theme.colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => AudioDetailsSheet(
      outputStatus: outputStatus,
      track: track,
      album: album,
    ),
  );
}

/// Modal bottom sheet showing the active output device, playback source, and audio specs.
class AudioDetailsSheet extends StatelessWidget {
  const AudioDetailsSheet({
    super.key,
    required this.outputStatus,
    required this.track,
    required this.album,
  });

  final AudioOutputStatus outputStatus;
  final Track? track;
  final Album? album;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final effectiveType =
        outputStatus.outputType ??
        (outputStatus.isUsbConnected ? AudioOutputType.usb : null);
    final routeLabel = switch (effectiveType) {
      AudioOutputType.usb => 'USB Audio',
      AudioOutputType.bluetooth => 'Bluetooth',
      AudioOutputType.wired => 'Wired Headphones',
      AudioOutputType.hdmi => 'HDMI',
      AudioOutputType.speaker => 'Phone Speaker',
      AudioOutputType.other || null => 'Audio Output',
    };
    final outputIcon = switch (effectiveType) {
      AudioOutputType.usb => Icons.usb_rounded,
      AudioOutputType.bluetooth => Icons.bluetooth_audio_rounded,
      AudioOutputType.wired => Icons.headphones_rounded,
      AudioOutputType.hdmi => Icons.tv_rounded,
      AudioOutputType.speaker => Icons.speaker_rounded,
      AudioOutputType.other || null => Icons.graphic_eq_rounded,
    };

    final trimmedDeviceName = outputStatus.deviceName?.trim();
    final deviceName =
        (trimmedDeviceName != null && trimmedDeviceName.isNotEmpty)
        ? trimmedDeviceName
        : (effectiveType == AudioOutputType.usb ? 'USB DAC' : routeLabel);

    final isOffline =
        (track?.localFilePath?.isNotEmpty ?? false) ||
        (album?.isDownloaded ?? false);
    final sourceLabel = isOffline ? 'Offline (Downloaded)' : 'Streaming';
    final formatExtension = track?.extension.trim().toUpperCase();
    final resolutionLabel = outputStatus.formatLabel;
    final bitrateLabel = outputStatus.bitrateLabel;
    final fileSizeBytes = track?.fileSizeBytes ?? 0;

    final rows = <_DetailRowData>[
      _DetailRowData(label: 'Source', value: sourceLabel),
      if (formatExtension != null && formatExtension.isNotEmpty)
        _DetailRowData(label: 'Format', value: formatExtension),
      if (resolutionLabel != null)
        _DetailRowData(label: 'Resolution', value: resolutionLabel),
      if (bitrateLabel != null)
        _DetailRowData(label: 'Bitrate', value: bitrateLabel),
      if (fileSizeBytes > 0)
        _DetailRowData(
          label: 'File Size',
          value: Formatters.formatBytes(fileSizeBytes),
        ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 32,
              height: 4,
              decoration: BoxDecoration(
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Audio Details',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    outputIcon,
                    size: 20,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        deviceName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        routeLabel,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          rows[i].label,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Flexible(
                          child: Text(
                            rows[i].value,
                            textAlign: TextAlign.end,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class const _DetailRowData({
  required final String label,
  required final String value,
});
