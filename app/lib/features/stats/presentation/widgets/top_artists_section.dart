import 'package:flutter/material.dart';
import 'package:hoardlib/features/library/presentation/screens/artist_detail_screen.dart';
import 'package:hoardlib/features/stats/models/listening_stats.dart';
import 'package:hoardlib/features/stats/models/stats_time_range.dart';
import 'package:hoardlib/features/stats/presentation/widgets/ranked_stats_section.dart';

/// Displays the ranked list of most-listened artists for the active period.
class TopArtistsSection extends StatelessWidget {
  const TopArtistsSection({
    super.key,
    required this.artists,
    required this.sortBy,
  });

  final List<ArtistStat> artists;
  final StatsSortBy sortBy;

  @override
  Widget build(BuildContext context) {
    return RankedStatsSection(
      title: 'TOP ARTISTS',
      sortBy: sortBy,
      items: [
        for (var i = 0; i < artists.length; i++)
          RankedStatItem(
            rank: i + 1,
            title: artists[i].name,
            subtitle:
                '${artists[i].uniqueAlbumCount} ${artists[i].uniqueAlbumCount == 1 ? 'album' : 'albums'} • '
                '${artists[i].uniqueTrackCount} ${artists[i].uniqueTrackCount == 1 ? 'track' : 'tracks'}',
            playCount: artists[i].playCount,
            totalListenedMs: artists[i].totalListenedMs,
            hasCover: artists[i].topAlbumHasCover,
            coverUrl: artists[i].topAlbumCoverUrl,
            localCoverPath: artists[i].topAlbumLocalCoverPath,
            artistImageName: artists[i].name,
            fallbackIcon: Icons.person_rounded,
            circularAvatar: true,
            onTap: artists[i].artistId > 0
                ? () {
                    final artist = artists[i];
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => ArtistDetailScreen(
                          artistId: artist.artistId,
                          artistName: artist.name,
                        ),
                      ),
                    );
                  }
                : null,
          ),
      ],
    );
  }
}
