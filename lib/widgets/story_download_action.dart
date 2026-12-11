import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/songlist_provider.dart';

class StoryDownloadAction extends StatelessWidget {
  final Map<String, dynamic> song;

  const StoryDownloadAction({super.key, required this.song});

  Future<void> _handleDownload(
    BuildContext context,
    SonglistProvider provider,
  ) async {
    final success = await provider.downloadSong(song);
    if (!context.mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Downloaded "${song['title'] ?? 'story'}" for offline play'),
          duration: const Duration(seconds: 2),
        ),
      );
    } else if (provider.downloadErrorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.downloadErrorMessage!),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _handleDelete(
    BuildContext context,
    SonglistProvider provider,
    dynamic songId,
  ) async {
    await provider.deleteDownloadedSong(songId);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Offline download removed'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SonglistProvider>(
      builder: (context, provider, _) {
        final songId = song['id'];
        final isDownloaded = provider.isSongDownloaded(songId);
        final isDownloading = provider.isSongDownloading(songId);
        final progress = provider.downloadProgress[songId] ?? 0.0;

        if (isDownloading) {
          final percent = (progress * 100).round();
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    value: progress > 0 ? progress : null,
                    strokeWidth: 2.5,
                  ),
                ),
                if (progress > 0) ...[
                  const SizedBox(width: 6),
                  Text(
                    '$percent%',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          );
        }

        if (isDownloaded) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Tooltip(
                message: 'Downloaded for offline play',
                child: Icon(Icons.check_circle, color: Colors.green, size: 22),
              ),
              IconButton(
                tooltip: 'Delete offline download',
                icon: const Icon(
                  Icons.delete_outline,
                  color: Colors.redAccent,
                ),
                onPressed: () => _handleDelete(context, provider, songId),
              ),
            ],
          );
        }

        return IconButton(
          tooltip: 'Download for offline',
          icon: const Icon(Icons.download),
          onPressed: () => _handleDownload(context, provider),
        );
      },
    );
  }
}
