import 'package:flutter/material.dart';
import 'package:hoardlib/features/library/presentation/screens/album_detail_screen.dart';
import 'package:hoardlib/features/stats/models/listening_stats.dart';
import 'package:hoardlib/features/stats/models/stats_time_range.dart';
import 'package:hoardlib/features/stats/presentation/widgets/ranked_stats_section.dart';

/// Displays the ranked list of most-listened tracks for the active period.
class TopTracksSection extends StatelessWidget {
  const TopTracksSection({
    super.key,
    required this.tracks,
    required this.sortBy,
  });

  final List<TrackStat> tracks;
  final StatsSortBy sortBy;

  @override
  Widget build(BuildContext context) {
    return RankedStatsSection(
      title: 'TOP TRACKS',
      sortBy: sortBy,
      items: [
        for (var i = 0; i < tracks.length; i++)
          RankedStatItem(
            rank: i + 1,
            title: tracks[i].title,
            subtitle: '${tracks[i].artistName} • ${tracks[i].albumTitle}',
            playCount: tracks[i].playCount,
            totalListenedMs: tracks[i].totalListenedMs,
            hasCover: tracks[i].albumHasCover,
            coverUrl: tracks[i].albumCoverUrl,
            localCoverPath: tracks[i].albumLocalCoverPath,
            fallbackIcon: Icons.music_note_rounded,
            onTap: tracks[i].albumId > 0
                ? () {
                    final track = tracks[i];
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            AlbumDetailScreen(albumId: track.albumId),
                      ),
                    );
                  }
                : null,
          ),
      ],
    );
  }
}
