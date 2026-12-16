/// Processing states emitted by the native Media3 audio engine.
enum ProcessingState { idle, loading, buffering, ready, completed }

/// Repeat modes supported by the audio player.
enum LoopMode { off, one, all }

/// Snapshot of playback state from the native audio engine.
class const PlayerState({
  required final bool playing,
  required final ProcessingState processingState,
}) {
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayerState &&
          runtimeType == other.runtimeType &&
          playing == other.playing &&
          processingState == other.processingState;

  @override
  int get hashCode => Object.hash(playing, processingState);
}

/// Active audio output route category reported by the native audio monitor.
enum AudioOutputType { usb, bluetooth, wired, hdmi, speaker, other }

/// Snapshot of the active audio output route and decoded track audio format.
class const AudioOutputStatus({
  final bool isUsbConnected = false,
  final AudioOutputType? outputType,
  final String? deviceName,
  final int? sampleRateHz,
  final int? bitDepth,
  final int? bitrateBps,
  final String? embeddedTitle,
  final String? embeddedArtist,
}) {
  /// Parses an [AudioOutputStatus] from a native platform event map.
  factory AudioOutputStatus.fromMap(Map<Object?, Object?> map) {
    final isUsb = map['isUsbConnected'] as bool? ?? false;
    final parsedType = switch (map['outputType'] as String?) {
      'usb' => AudioOutputType.usb,
      'bluetooth' => AudioOutputType.bluetooth,
      'wired' => AudioOutputType.wired,
      'hdmi' => AudioOutputType.hdmi,
      'speaker' => AudioOutputType.speaker,
      'other' => AudioOutputType.other,
      _ => isUsb ? AudioOutputType.usb : null,
    };

    return AudioOutputStatus(
      isUsbConnected: isUsb || parsedType == AudioOutputType.usb,
      outputType: parsedType,
      deviceName: map['deviceName'] as String?,
      sampleRateHz: (map['sampleRateHz'] as num?)?.toInt(),
      bitDepth: (map['bitDepth'] as num?)?.toInt(),
      bitrateBps: (map['bitrateBps'] as num?)?.toInt(),
      embeddedTitle: map['embeddedTitle'] as String?,
      embeddedArtist: map['embeddedArtist'] as String?,
    );
  }

  /// Formats [bitrateBps] in kbps (e.g., `320 kbps`) when positive.
  static String? formatBitrate(int? bitrateBps) {
    if (bitrateBps == null || bitrateBps <= 0) return null;
    final kbps = (bitrateBps / 1000).round();
    return kbps > 0 ? '$kbps kbps' : '<1 kbps';
  }

  /// Formats the sample rate and bit depth (e.g., `96 kHz / 24-bit`) when known.
  String? get formatLabel {
    final rate = sampleRateHz;
    final depth = bitDepth;
    if (rate == null && depth == null) return null;
    final rateText = rate != null
        ? (rate % 1000 == 0
              ? '${rate ~/ 1000} kHz'
              : '${(rate / 1000).toStringAsFixed(1)} kHz')
        : null;
    final depthText = depth != null ? '$depth-bit' : null;
    return [rateText, depthText].whereType<String>().join(' / ');
  }

  /// Formatted bitrate string (e.g., `320 kbps`) when available from native format.
  String? get bitrateLabel => formatBitrate(bitrateBps);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioOutputStatus &&
          runtimeType == other.runtimeType &&
          isUsbConnected == other.isUsbConnected &&
          outputType == other.outputType &&
          deviceName == other.deviceName &&
          sampleRateHz == other.sampleRateHz &&
          bitDepth == other.bitDepth &&
          bitrateBps == other.bitrateBps &&
          embeddedTitle == other.embeddedTitle &&
          embeddedArtist == other.embeddedArtist;

  @override
  int get hashCode => Object.hash(
    isUsbConnected,
    outputType,
    deviceName,
    sampleRateHz,
    bitDepth,
    bitrateBps,
    embeddedTitle,
    embeddedArtist,
  );
}
