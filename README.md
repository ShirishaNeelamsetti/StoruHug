# Bedtime Stories

A simple Flutter app to listen to bedtime stories.

## What This App Does

1. **Story List** (`lib/features/songlist.dart`)
   - Loads 6 stories from `assets/songs.json` (id, title, age group, length, cover image link, and MP3 audio link).
   - Uses free sample MP3 files and images.
   - Lets you filter stories by age group (`All`, `3-4`, `4-5`, `5-6`).
  

2. **Player Screen** (`lib/features/selectedsong.dart`)
   - Play, pause, move the seek bar, and jump 10 seconds back or forward.
   - Uses `just_audio` and `just_audio_background`.
   - Keeps playing when the phone screen is locked, with controls on the lock screen.

3. **Mini-Player** (`lib/features/mini_player.dart`)
   - Shows a small bar at the bottom of the screen with the current story and a play/pause button.
   - Tap the story name to go back to the full player screen.

4. **Remember Where You Stopped** (`lib/services/sharedpreferences_service.dart`)
   - Saves the last story and time using `shared_preferences`.
   - Shows a **Continue Play** button at the top of the list so you can start from the same spot next time, even after closing the app.

5. **Download for Offline Listening** (`lib/widgets/story_download_action.dart`)
   - Tap the download button on a story to save it to your phone.
   - Shows download progress while saving.
   - Shows a `✓` on saved stories, plays them without internet, and lets you delete them anytime.

## Main Files

- `assets/songs.json` — List of 6 stories
- `lib/main.dart` — App start and background audio setup
- `lib/features/songlist.dart` — Story list screen
- `lib/features/selectedsong.dart` — Audio player screen
- `lib/features/mini_player.dart` — Bottom mini-player bar
- `lib/providers/songlist_provider.dart` — Handles audio, filters, saved time, and downloads
- `lib/services/sharedpreferences_service.dart` — Saves playback time
- `lib/widgets/story_cover_image.dart` — Shows story cover images
- `lib/widgets/story_download_action.dart` — Download, progress, check mark, and delete buttons

## How to Run

```bash
flutter pub get
flutter run
```
