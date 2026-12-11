import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:just_audio/just_audio.dart';

import '../providers/songlist_provider.dart';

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

        return Scaffold(
          appBar: AppBar(
            title: const Text('Now Playing'),
            centerTitle: true,
            actions: [
              Builder(
                builder: (context) {
                  final songId = song['id'];
                  final isDownloaded = provider.isSongDownloaded(songId);
                  final isDownloading = provider.isSongDownloading(songId);
                  final progress = provider.downloadProgress[songId] ?? 0.0;

                  if (isDownloading) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            value: progress > 0 ? progress : null,
                            strokeWidth: 2.5,
                          ),
                        ),
                      ),
                    );
                  }

                  if (isDownloaded) {
                    return IconButton(
                      tooltip: 'Delete offline download',
                      icon: const Icon(Icons.check_circle, color: Colors.green),
                      onPressed: () => provider.deleteDownloadedSong(songId),
                    );
                  }

                  return IconButton(
                    tooltip: 'Download story',
                    icon: const Icon(Icons.download),
                    onPressed: () => provider.downloadSong(song),
                  );
                },
              ),
            ],
          ),
          body: provider.isLoading
              ? const Center(child: CircularProgressIndicator())
              : provider.errorMessage != null
              ? Center(child: Text(provider.errorMessage!))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),

                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Song cover image
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Image.network(
                          song['coverImageUrl'] ?? '',
                          height: 250,
                          width: 250,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              height: 250,
                              width: 250,
                              color: Colors.deepPurple.shade100,
                              child: const Icon(Icons.music_note, size: 80),
                            );
                          },
                        ),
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

                      const SizedBox(height: 25),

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
