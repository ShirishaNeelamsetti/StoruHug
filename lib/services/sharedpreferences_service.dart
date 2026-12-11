import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesService {
  Future<void> saveSongProgress({required int id, required int time}) async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setInt("songid", id);
    await preferences.setInt("time", time);
  }

  Future<Map<String, int>?> getSongProgress() async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    final int? id = preferences.getInt("songid");
    final int? time = preferences.getInt("time");

    if (id == null || time == null) {
      return null;
    }

    return {'id': id, 'time': time};
  }

  Future<void> clearSongProgress() async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.remove("songid");
    await preferences.remove("time");
  }
}
