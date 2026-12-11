import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../services/sharedpreferences_service.dart';

class SonglistProvider extends ChangeNotifier {
  final AudioPlayer player = AudioPlayer();
  final SharedPreferencesService pref = SharedPreferencesService();

  List songs = [];
  Map<String, dynamic> selectedsongs = {};
  Map<String, int>? previoussong = {};

  // Offline download state
  Map<dynamic, String> downloadedPaths = {}; // songId -> local file path
  Map<dynamic, double> downloadProgress = {}; // songId -> 0.0 to 1.0

  bool isLoading = false;
  bool isSongsLoading = false;
  String? errorMessage;
  double playbackSpeed = 1.0;

  StreamSubscription<Duration>? _positionSub;
  int _lastSavedSecond = -1;

  SonglistProvider() {
    _listenToPosition();
  }

  bool isSongDownloaded(dynamic songId) => downloadedPaths.containsKey(songId);
  bool isSongDownloading(dynamic songId) => downloadProgress.containsKey(songId);

  // Scan local directory for existing offline audio files
  Future<void> loadDownloadedSongs() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final storiesDir = Directory('${dir.path}/stories');
      if (!await storiesDir.exists()) return;

      final Map<dynamic, String> found = {};
      for (final song in songs) {
        final id = song['id'];
        final file = File('${storiesDir.path}/story_$id.mp3');
        if (await file.exists() && await file.length() > 0) {
          found[id] = file.path;
        }
      }
      downloadedPaths = found;
      notifyListeners();
    } catch (e) {
      debugPrint('Error scanning downloaded songs: $e');
    }
  }

  // Download audio file with streaming progress
  Future<void> downloadSong(Map<String, dynamic> song) async {
    final id = song['id'];
    final url = song['audioUrl'] as String?;
    if (id == null || url == null || isSongDownloading(id)) return;

    downloadProgress[id] = 0.0;
    notifyListeners();

    http.Client? client;
    IOSink? sink;

    try {
      final dir = await getApplicationDocumentsDirectory();
      final storiesDir = Directory('${dir.path}/stories');
      if (!await storiesDir.exists()) {
        await storiesDir.create(recursive: true);
      }

      final tempFile = File('${storiesDir.path}/story_$id.tmp');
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

      downloadProgress.remove(id);
      downloadedPaths[id] = finalFile.path;
      notifyListeners();
    } catch (e) {
      await sink?.close();
      downloadProgress.remove(id);
      errorMessage = 'Download failed: $e';
      notifyListeners();
    } finally {
      client?.close();
    }
  }

  // Delete a downloaded audio file
  Future<void> deleteDownloadedSong(dynamic songId) async {
    try {
      final path = downloadedPaths[songId];
      if (path != null) {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      }
      downloadedPaths.remove(songId);
      notifyListeners();
    } catch (e) {
      errorMessage = 'Unable to delete download: $e';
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

  // Initialize audio player: uses local file if downloaded, otherwise streams URL
  Future<void> initializePlayer({Duration? initialPosition}) async {
    try {
      isLoading = true;
      errorMessage = null;
      playbackSpeed = 1.0;
      notifyListeners();

      await player.stop();
      await player.setSpeed(playbackSpeed);

      final songId = selectedsongs['id'];
      final localPath = downloadedPaths[songId];

      if (localPath != null && await File(localPath).exists()) {
        await player.setFilePath(localPath);
      } else {
        await player.setUrl(selectedsongs['audioUrl'] as String);
      }

      if (initialPosition != null && initialPosition > Duration.zero) {
        await player.seek(initialPosition);
      }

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
    _saveCurrentProgress();
    player.dispose();
    super.dispose();
  }
}