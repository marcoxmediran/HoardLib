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

/// Snapshot of the active audio output route and decoded track audio format.
class const AudioOutputStatus({
  final bool isUsbConnected = false,
  final String? deviceName,
  final int? sampleRateHz,
  final int? bitDepth,
}) {
  /// Parses an [AudioOutputStatus] from a native platform event map.
  factory AudioOutputStatus.fromMap(Map<Object?, Object?> map) {
    return AudioOutputStatus(
      isUsbConnected: map['isUsbConnected'] as bool? ?? false,
      deviceName: map['deviceName'] as String?,
      sampleRateHz: (map['sampleRateHz'] as num?)?.toInt(),
      bitDepth: (map['bitDepth'] as num?)?.toInt(),
    );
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

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioOutputStatus &&
          runtimeType == other.runtimeType &&
          isUsbConnected == other.isUsbConnected &&
          deviceName == other.deviceName &&
          sampleRateHz == other.sampleRateHz &&
          bitDepth == other.bitDepth;

  @override
  int get hashCode =>
      Object.hash(isUsbConnected, deviceName, sampleRateHz, bitDepth);
}
