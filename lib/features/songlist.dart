import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/songlist_provider.dart';
import '../widgets/story_cover_image.dart';
import '../widgets/story_download_action.dart';
import 'mini_player.dart';
import 'selectedsong.dart';

class SongsListPage extends StatelessWidget {
  const SongsListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const MiniPlayer(),
      appBar: AppBar(
        title: const Text(
          'Bedtime Stories',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: Consumer<SonglistProvider>(
        builder: (context, provider, child) {
          if (provider.isSongsLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.errorMessage != null && provider.songs.isEmpty) {
            return Center(child: Text(provider.errorMessage!));
          }

          if (provider.songs.isEmpty) {
            return const Center(child: Text('No songs available'));
          }

          // Get filtered songs from Provider
          final filteredSongs = provider.filteredSongs;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Age Group Dropdown
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Text(
                      'Age Group:',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 15),
                    const SizedBox(width: 15),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: provider.selectedAgeGroup,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        items: provider.ageGroups.map((age) {
                          return DropdownMenuItem<String>(
                            value: age,
                            child: Text(
                              age == 'All' ? 'All Age Groups' : '$age Years',
                            ),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            provider.filterByAgeGroup(value);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Story count
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  '${filteredSongs.length} stories available',
                  style: const TextStyle(color: Colors.grey, fontSize: 14),
                ),
              ),

              const SizedBox(height: 10),
              if (provider.previoussong != null &&
                  provider.previoussong!.isNotEmpty)
                Row(
                  children: [
                    const Text("Continue Play"),
                    IconButton(
                      onPressed: () async {
                        final resumed = await provider.continuePreviousSong();
                        if (resumed && context.mounted) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const Selectedsongpage(),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.play_arrow),
                    ),
                  ],
                ),

              // Song List
              Expanded(
                child: filteredSongs.isEmpty
                    ? const Center(
                        child: Text('No songs available for this age group'),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: filteredSongs.length,
                        itemBuilder: (context, index) {
                          final song = Map<String, dynamic>.from(
                            filteredSongs[index] as Map,
                          );
                          final songId = song['id'];
                          final isDownloaded = provider.isSongDownloaded(songId);

                          return Card(
                            margin: const EdgeInsets.only(bottom: 15),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(10),
                              leading: StoryCoverImage(
                                localPath: provider.localCoverPath(songId),
                                networkUrl: song['coverImageUrl'] as String?,
                                width: 65,
                                height: 65,
                                borderRadius: 10,
                              ),
                              title: Text(
                                song['title'] ?? '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                'Age: ${song['ageGroup']}  •  ${song['length']}'
                                '${isDownloaded ? '  •  Offline ✓' : ''}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  StoryDownloadAction(song: song),
                                  const Icon(
                                    Icons.play_circle_fill,
                                    color: Colors.deepPurple,
                                    size: 32,
                                  ),
                                ],
                              ),
                              onTap: () async {
                                await provider.selectSong(song);

                                if (!context.mounted) return;

                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const Selectedsongpage(),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
