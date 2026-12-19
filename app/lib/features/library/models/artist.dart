import 'package:flutter/foundation.dart';
import 'package:hoardlib/features/library/models/album.dart';

/// Represents a music artist and their associated albums.
class const Artist({
  required final int id,
  required final String name,
  final List<Album> albums = const [],
}) {
  /// Returns a copy of this artist with the specified fields updated.
  Artist copyWith({int? id, String? name, List<Album>? albums}) {
    return Artist(
      id: id ?? this.id,
      name: name ?? this.name,
      albums: albums ?? this.albums,
    );
  }

  /// Parses an [Artist] from a JSON map.
  factory Artist.fromJson(Map<String, dynamic> json) {
    final rawAlbums = json['albums'];
    final parsedAlbums = rawAlbums is List
        ? rawAlbums
              .map((a) => Album.fromJson(a as Map<String, dynamic>))
              .toList()
        : <Album>[];

    return Artist(
      id: json['id'] as int,
      name: json['name'] as String? ?? 'Unknown Artist',
      albums: parsedAlbums,
    );
  }

  /// Serializes this artist to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'albums': albums.map((a) => a.toJson()).toList(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Artist &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          listEquals(albums, other.albums);

  @override
  int get hashCode => Object.hash(id, name, Object.hashAll(albums));
}
