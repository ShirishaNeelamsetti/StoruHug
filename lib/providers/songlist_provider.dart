import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';

import '../services/sharedpreferences_service.dart';

class SonglistProvider extends ChangeNotifier {
  final AudioPlayer player = AudioPlayer();
  final SharedPreferencesService pref = SharedPreferencesService();

  List songs = [];
  Map<String, dynamic> selectedsongs = {};
  Map<String, int>? previoussong = {};

  // Offline download state
  Map<dynamic, String> downloadedPaths = {}; // songId -> local audio path
  Map<dynamic, String> downloadedCoverPaths = {}; // songId -> local cover path
  Map<dynamic, double> downloadProgress = {}; // songId -> 0.0 to 1.0

  bool isLoading = false;
  bool isSongsLoading = false;
  String? errorMessage;
  String? downloadErrorMessage;
  double playbackSpeed = 1.0;

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<PlayerState>? _playerStateSub;
  int _lastSavedSecond = -1;
  bool _wasPlaying = false;

  SonglistProvider() {
    _listenToPosition();
    _listenToPlayerState();
  }

  bool isSongDownloaded(dynamic songId) => downloadedPaths.containsKey(songId);
  bool isSongDownloading(dynamic songId) => downloadProgress.containsKey(songId);
  String? localCoverPath(dynamic songId) => downloadedCoverPaths[songId];

  bool get isPlayingOffline =>
      selectedsongs.isNotEmpty && isSongDownloaded(selectedsongs['id']);

  Future<Directory> _getStoriesDirectory() async {
    final dir = await getApplicationDocumentsDirectory();
    final storiesDir = Directory('${dir.path}/stories');
    if (!await storiesDir.exists()) {
      await storiesDir.create(recursive: true);
    }
    return storiesDir;
  }

  // Scan local directory for existing offline audio and cover files
  Future<void> loadDownloadedSongs() async {
    if (kIsWeb) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final storiesDir = Directory('${dir.path}/stories');
      if (!await storiesDir.exists()) return;

      final Map<dynamic, String> foundAudio = {};
      final Map<dynamic, String> foundCovers = {};
      for (final song in songs) {
        final id = song['id'];
        final audioFile = File('${storiesDir.path}/story_$id.mp3');
        if (await audioFile.exists() && await audioFile.length() > 0) {
          foundAudio[id] = audioFile.path;
        }
        final coverFile = File('${storiesDir.path}/cover_$id.jpg');
        if (await coverFile.exists() && await coverFile.length() > 0) {
          foundCovers[id] = coverFile.path;
        }
      }
      downloadedPaths = foundAudio;
      downloadedCoverPaths = foundCovers;
      notifyListeners();
    } catch (e) {
      debugPrint('Error scanning downloaded songs: $e');
    }
  }

  Future<String?> _resolveLocalAudioPath(dynamic songId) async {
    if (kIsWeb || songId == null) return null;

    final cached = downloadedPaths[songId];
    if (cached != null) {
      final file = File(cached);
      if (await file.exists() && await file.length() > 0) {
        return cached;
      }
    }

    final dir = await getApplicationDocumentsDirectory();
    final fallbackFile = File('${dir.path}/stories/story_$songId.mp3');
    if (await fallbackFile.exists() && await fallbackFile.length() > 0) {
      downloadedPaths[songId] = fallbackFile.path;
      return fallbackFile.path;
    }

    return null;
  }

  Future<void> _downloadCoverImage(
    dynamic songId,
    String? coverUrl,
    Directory storiesDir,
  ) async {
    if (coverUrl == null || coverUrl.isEmpty) return;
    try {
      final coverFile = File('${storiesDir.path}/cover_$songId.jpg');
      final response = await http.get(Uri.parse(coverUrl));
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        await coverFile.writeAsBytes(response.bodyBytes);
        downloadedCoverPaths[songId] = coverFile.path;
      }
    } catch (_) {
      // Best-effort cover cache; audio offline playback does not depend on it.
    }
  }

  // Download audio file with streaming progress for offline playback
  Future<bool> downloadSong(Map<String, dynamic> song) async {
    if (kIsWeb) {
      downloadErrorMessage = 'Offline downloads are not supported on Web.';
      notifyListeners();
      return false;
    }

    final id = song['id'];
    final url = song['audioUrl'] as String?;
    if (id == null || url == null || isSongDownloading(id)) return false;

    downloadErrorMessage = null;
    downloadProgress[id] = 0.0;
    notifyListeners();

    http.Client? client;
    IOSink? sink;
    File? tempFile;

    try {
      final storiesDir = await _getStoriesDirectory();
      tempFile = File('${storiesDir.path}/story_$id.tmp');
      final finalFile = File('${storiesDir.path}/story_$id.mp3');

      client = http.Client();
      final request = http.Request('GET', Uri.parse(url));
      final response = await client.send(request);

      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }

      final totalBytes = response.contentLength ?? 0;
      int receivedBytes = 0;
      sink = tempFile.openWrite();

      await for (final chunk in response.stream) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0) {
          downloadProgress[id] = (receivedBytes / totalBytes).clamp(0.0, 1.0);
          notifyListeners();
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await tempFile.rename(finalFile.path);

      await _downloadCoverImage(
        id,
        song['coverImageUrl'] as String?,
        storiesDir,
      );

      downloadProgress.remove(id);
      downloadedPaths[id] = finalFile.path;
      notifyListeners();
      return true;
    } catch (e) {
      await sink?.close();
      if (tempFile != null && await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      downloadProgress.remove(id);
      downloadErrorMessage = 'Download failed: $e';
      notifyListeners();
      return false;
    } finally {
      client?.close();
    }
  }

  // Delete a downloaded audio file (and cached cover if present)
  Future<void> deleteDownloadedSong(dynamic songId) async {
    if (kIsWeb) return;
    try {
      final isCurrent = selectedsongs['id'] == songId;
      final savedPosition = isCurrent ? player.position : null;

      if (isCurrent) {
        await player.stop();
      }

      final path = downloadedPaths[songId];
      if (path != null) {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      }

      final coverPath = downloadedCoverPaths[songId];
      if (coverPath != null) {
        final coverFile = File(coverPath);
        if (await coverFile.exists()) {
          await coverFile.delete();
        }
      }

      downloadedPaths.remove(songId);
      downloadedCoverPaths.remove(songId);
      notifyListeners();

      if (isCurrent) {
        await initializePlayer(initialPosition: savedPosition);
      }
    } catch (e) {
      downloadErrorMessage = 'Unable to delete download: $e';
      notifyListeners();
    }
  }

  // Automatically save progress every 3 seconds while playing
  void _listenToPosition() {
    _positionSub = player.positionStream.listen((position) {
      if (player.playing && selectedsongs.isNotEmpty) {
        final currentSec = position.inSeconds;
        if (currentSec > 0 && (currentSec - _lastSavedSecond).abs() >= 3) {
          _lastSavedSecond = currentSec;
          _saveCurrentProgress();
        }
      }
    });
  }

  // Save progress immediately if paused from lock screen / notification controls
  void _listenToPlayerState() {
    _playerStateSub = player.playerStateStream.listen((state) {
      if (_wasPlaying && !state.playing && selectedsongs.isNotEmpty) {
        _saveCurrentProgress();
      }
      _wasPlaying = state.playing;
    });
  }

  Future<void> _saveCurrentProgress() async {
    if (selectedsongs.isEmpty) return;
    final id = selectedsongs['id'];
    final time = player.position.inSeconds;
    if (id != null && time > 0) {
      await pref.saveSongProgress(id: id, time: time);
      previoussong = {'id': id, 'time': time};
    }
  }

  // Load songs from JSON, saved progress, and offline files
  Future<void> getSongs() async {
    try {
      isSongsLoading = true;
      errorMessage = null;
      notifyListeners();

      final response = await rootBundle.loadString('assets/songs.json');
      final decodedData = jsonDecode(response) as List<dynamic>;

      songs = decodedData
          .map((song) => Map<String, dynamic>.from(song))
          .toList();

      await getpreviousselectedsong();
      await loadDownloadedSongs();

      isSongsLoading = false;
      notifyListeners();
    } catch (e) {
      isSongsLoading = false;
      errorMessage = 'Unable to load songs: $e';
      notifyListeners();
    }
  }

  Future<void> getpreviousselectedsong() async {
    previoussong = await pref.getSongProgress();
  }

  Future<void> selectSong(Map<String, dynamic> song) async {
    selectedsongs = song;
    _lastSavedSecond = -1;
    await initializePlayer();
  }

  Future<bool> continuePreviousSong() async {
    if (previoussong == null || previoussong!.isEmpty) return false;

    final savedId = previoussong!['id'];
    final savedSeconds = previoussong!['time'] ?? 0;

    final matchingSong = songs.firstWhere(
      (s) => s['id'] == savedId,
      orElse: () => {},
    );

    if (matchingSong.isEmpty) return false;

    selectedsongs = matchingSong;
    await initializePlayer(initialPosition: Duration(seconds: savedSeconds));
    await playAudio();
    return true;
  }

  // Initialize audio player with MediaItem metadata for background & lock-screen controls.
  // Plays from local file when downloaded (offline), otherwise streams from URL.
  Future<void> initializePlayer({Duration? initialPosition}) async {
    try {
      isLoading = true;
      errorMessage = null;
      playbackSpeed = 1.0;
      notifyListeners();

      await player.stop();
      await player.setSpeed(playbackSpeed);

      final songId = selectedsongs['id'];
      final localPath = await _resolveLocalAudioPath(songId);
      final localCover = downloadedCoverPaths[songId];
      final coverUrl = selectedsongs['coverImageUrl'] as String?;

      Uri? artUri;
      if (!kIsWeb && localCover != null && await File(localCover).exists()) {
        artUri = Uri.file(localCover);
      } else if (coverUrl != null && coverUrl.isNotEmpty) {
        artUri = Uri.tryParse(coverUrl);
      }

      final mediaItem = MediaItem(
        id: songId.toString(),
        album: 'Age ${selectedsongs['ageGroup'] ?? ''}',
        title: (selectedsongs['title'] as String?) ?? 'Bedtime Story',
        artUri: artUri,
      );

      final AudioSource audioSource;
      if (localPath != null) {
        audioSource = AudioSource.file(localPath, tag: mediaItem);
      } else {
        audioSource = AudioSource.uri(
          Uri.parse(selectedsongs['audioUrl'] as String),
          tag: mediaItem,
        );
      }

      await player.setAudioSource(
        audioSource,
        initialPosition:
            (initialPosition != null && initialPosition > Duration.zero)
                ? initialPosition
                : null,
      );

      isLoading = false;
      notifyListeners();
    } catch (e) {
      isLoading = false;
      errorMessage = 'Unable to load audio: $e';
      notifyListeners();
    }
  }

  Future<void> playAudio() async {
    if (player.processingState == ProcessingState.completed) {
      await player.seek(Duration.zero);
    }
    await player.play();
    notifyListeners();
  }

  Future<void> pauseAudio() async {
    await player.pause();
    await _saveCurrentProgress();
    notifyListeners();
  }

  Future<void> playPause() async {
    if (player.playing) {
      await pauseAudio();
    } else {
      await playAudio();
    }
  }

  Future<void> skipBackward() async {
    final newPosition = player.position - const Duration(seconds: 10);
    await player.seek(
      newPosition < Duration.zero ? Duration.zero : newPosition,
    );
    await _saveCurrentProgress();
  }

  Future<void> skipForward() async {
    final duration = player.duration ?? Duration.zero;
    final newPosition = player.position + const Duration(seconds: 10);
    await player.seek(newPosition > duration ? duration : newPosition);
    await _saveCurrentProgress();
  }

  Future<void> seekAudio(double value) async {
    await player.seek(Duration(milliseconds: value.toInt()));
    await _saveCurrentProgress();
  }

  Future<void> changeSpeed(double speed) async {
    playbackSpeed = speed;
    await player.setSpeed(speed);
    notifyListeners();
  }

  String formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String selectedAgeGroup = 'All';
  List<String> ageGroups = ['All', '3-4', '4-5', '5-6'];

  List get filteredSongs {
    if (selectedAgeGroup == 'All') return songs;
    return songs.where((song) => song['ageGroup'] == selectedAgeGroup).toList();
  }

  void filterByAgeGroup(String ageGroup) {
    selectedAgeGroup = ageGroup;
    notifyListeners();
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _playerStateSub?.cancel();
    _saveCurrentProgress();
    player.dispose();
    super.dispose();
  }
}
