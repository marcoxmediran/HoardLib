/// Summary returned by the server after a library scan completes.
class const ScanSummary({
  required final int artistsScanned,
  required final int albumsScanned,
  required final int tracksScanned,
  required final int durationMs,
  required final String status,
}) {
  /// Parses a [ScanSummary] from a JSON map.
  factory ScanSummary.fromJson(Map<String, dynamic> json) {
    return ScanSummary(
      artistsScanned: (json['artistsScanned'] as num?)?.toInt() ?? 0,
      albumsScanned: (json['albumsScanned'] as num?)?.toInt() ?? 0,
      tracksScanned: (json['tracksScanned'] as num?)?.toInt() ?? 0,
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? 'SUCCESS',
    );
  }
}
