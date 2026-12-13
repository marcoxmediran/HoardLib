import 'package:flutter/material.dart';
import 'package:hoardlib/features/library/presentation/screens/album_detail_screen.dart';
import 'package:hoardlib/features/stats/models/listening_stats.dart';
import 'package:hoardlib/features/stats/models/stats_time_range.dart';
import 'package:hoardlib/features/stats/presentation/widgets/ranked_stats_section.dart';

/// Displays the ranked list of most-listened albums for the active period.
class TopAlbumsSection extends StatelessWidget {
  const TopAlbumsSection({
    super.key,
    required this.albums,
    required this.sortBy,
  });

  final List<AlbumStat> albums;
  final StatsSortBy sortBy;

  @override
  Widget build(BuildContext context) {
    return RankedStatsSection(
      title: 'TOP ALBUMS',
      sortBy: sortBy,
      items: [
        for (var i = 0; i < albums.length; i++)
          RankedStatItem(
            rank: i + 1,
            title: albums[i].title,
            subtitle: albums[i].artistName,
            playCount: albums[i].playCount,
            totalListenedMs: albums[i].totalListenedMs,
            hasCover: albums[i].hasCover,
            coverUrl: albums[i].coverUrl,
            localCoverPath: albums[i].localCoverPath,
            fallbackIcon: Icons.album_rounded,
            onTap: albums[i].albumId > 0
                ? () {
                    final album = albums[i];
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            AlbumDetailScreen(albumId: album.albumId),
                      ),
                    );
                  }
                : null,
          ),
      ],
    );
  }
}
