import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/songlist_provider.dart';
import '../widgets/story_cover_image.dart';
import 'selectedsong.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SonglistProvider>(
      builder: (context, provider, child) {
        final song = provider.selectedsongs;

        if (song.isEmpty) {
          return const SizedBox.shrink();
        }

        return Container(
          margin: const EdgeInsets.all(10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.deepPurple.shade50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              // Story image (uses offline file when downloaded)
              StoryCoverImage(
                localPath: provider.localCoverPath(song['id']),
                networkUrl: song['coverImageUrl'] as String?,
                width: 45,
                height: 45,
                borderRadius: 8,
              ),

              const SizedBox(width: 12),

              // Story title
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const Selectedsongpage(),
                      ),
                    );
                  },
                  child: Text(
                    song['title'] ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),

              // Play/Pause button
              StreamBuilder<bool>(
                stream: provider.player.playingStream,
                builder: (context, snapshot) {
                  final isPlaying = snapshot.data ?? false;

                  return IconButton(
                    onPressed: provider.playPause,
                    icon: Icon(
                      isPlaying
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_fill,
                      color: Colors.deepPurple,
                      size: 35,
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
