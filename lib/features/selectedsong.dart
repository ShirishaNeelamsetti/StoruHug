import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/songlist_provider.dart';
import '../widgets/story_cover_image.dart';
import '../widgets/story_download_action.dart';

class Selectedsongpage extends StatelessWidget {
  const Selectedsongpage({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SonglistProvider>(
      builder: (context, provider, child) {
        final song = provider.selectedsongs;

        if (song.isEmpty) {
          return const Scaffold(body: Center(child: Text('No song selected')));
        }

        final songId = song['id'];
        final isOffline = provider.isPlayingOffline;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Now Playing'),
            centerTitle: true,
            actions: [StoryDownloadAction(song: song)],
          ),
          body: provider.isLoading
              ? const Center(child: CircularProgressIndicator())
              : provider.errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      provider.errorMessage!,
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Song cover image (uses offline file when downloaded)
                      StoryCoverImage(
                        localPath: provider.localCoverPath(songId),
                        networkUrl: song['coverImageUrl'] as String?,
                        width: 250,
                        height: 250,
                        borderRadius: 20,
                        fallbackIconSize: 80,
                      ),

                      const SizedBox(height: 25),

                      // Song title
                      Text(
                        song['title'] ?? '',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        'Age group: ${song['ageGroup'] ?? ''}',
                        style: const TextStyle(
                          fontSize: 15,
                          color: Colors.grey,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Chip(
                        avatar: Icon(
                          isOffline ? Icons.offline_pin : Icons.cloud_queue,
                          size: 18,
                          color: isOffline ? Colors.green : Colors.deepPurple,
                        ),
                        label: Text(
                          isOffline ? 'Playing Offline' : 'Streaming Online',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Audio slider and duration
                      StreamBuilder<Duration>(
                        stream: provider.player.positionStream,
                        builder: (context, snapshot) {
                          final position = snapshot.data ?? Duration.zero;
                          final duration =
                              provider.player.duration ?? Duration.zero;
                          final maxValue = duration.inMilliseconds.toDouble();
                          final currentValue = position.inMilliseconds
                              .toDouble()
                              .clamp(0.0, maxValue > 0 ? maxValue : 1.0);

                          return Column(
                            children: [
                              Slider(
                                min: 0,
                                max: maxValue > 0 ? maxValue : 1,
                                value: currentValue,
                                onChanged: maxValue <= 0
                                    ? null
                                    : (value) {
                                        provider.seekAudio(value);
                                      },
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(provider.formatDuration(position)),
                                  Text(provider.formatDuration(duration)),
                                ],
                              ),
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 20),

                      // Playback controls
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            onPressed: provider.skipBackward,
                            icon: const Icon(Icons.replay_10),
                            iconSize: 38,
                          ),
                          const SizedBox(width: 20),
                          StreamBuilder<PlayerState>(
                            stream: provider.player.playerStateStream,
                            builder: (context, snapshot) {
                              final isPlaying = snapshot.data?.playing ?? false;

                              return IconButton(
                                onPressed: provider.playPause,
                                icon: Icon(
                                  isPlaying
                                      ? Icons.pause_circle_filled
                                      : Icons.play_circle_fill,
                                  color: Colors.deepPurple,
                                ),
                                iconSize: 70,
                              );
                            },
                          ),
                          const SizedBox(width: 20),
                          IconButton(
                            onPressed: provider.skipForward,
                            icon: const Icon(Icons.forward_10),
                            iconSize: 38,
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Playback speed
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Playback speed:',
                            style: TextStyle(fontSize: 16),
                          ),
                          const SizedBox(width: 12),
                          DropdownButton<double>(
                            value: provider.playbackSpeed,
                            items: [0.5, 1.0, 1.5, 2.0]
                                .map(
                                  (speed) => DropdownMenuItem<double>(
                                    value: speed,
                                    child: Text('${speed}x'),
                                  ),
                                )
                                .toList(),
                            onChanged: (speed) {
                              if (speed != null) {
                                provider.changeSpeed(speed);
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}
