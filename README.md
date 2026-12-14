# SkillSwap

**Trade skills with students nearby.** SkillSwap is a hyper-local, barter-style
learning app: teach Flutter, learn guitar; teach Python, learn UI design. No
money changes hands, just skills.

It is a **frontend-only, 100 % offline** Flutter app built as a college project
showcase. There is no backend, no Firebase, no REST calls and no network
images. Everything you see comes from one bundled file, `assets/mock_data.json`.

## Features

| Tab | What it does |
| --- | --- |
| **Home** | Feed of skill posts with `FilterChip`s (All, Tech, Design, Music, Languages), Like and Bookmark toggles, a saved-posts sheet and a **Request Swap** button. |
| **Explore** | Live search by skill or area. Peers are always sorted by distance (`1.2 km away`). |
| **Post** | Validated form (skill to teach, category, skill to learn, area). The new card appears at the top of the feed and the app jumps to Home. |
| **Swaps** | **Requests** (accept or decline received requests, cancel sent ones) and **Messages** (threads with a working mock chat; accepting a request opens a chat). |
| **Profile** | Name, bio, teach/learn chips, **Swaps Completed** counter and a working Dark/Light switch. |

Also: Material 3 light and dark themes, adaptive launcher icon, back button
returns to Home before leaving the app, and the layout is tested down to a
320 dp wide phone.

## Tech stack

* Flutter 3.50 / Dart 3.14, Material 3 (`useMaterial3: true`, `ColorScheme.fromSeed`)
* State management: a single `AppState extends ChangeNotifier` with `provider`
* Dependencies: **only** `provider` and `google_fonts` (Poppins is bundled in
  `assets/google_fonts/`, so fonts never hit the network)

## Project structure

```
assets/
  mock_data.json            all users, posts, requests, chats, text templates
  google_fonts/             bundled Poppins .ttf files (offline)
lib/
  main.dart                 theme (light + dark), NavigationBar + IndexedStack
  models/models.dart        Peer, UserProfile, SkillPost, SwapRequest,
                            ChatThread, ChatMessage
  state/app_state.dart      the single ChangeNotifier (all app logic)
  widgets/skill_card.dart   SkillCard, PeerCard, avatar, shared helpers
  screens/
    feed_screen.dart        Home
    explore_screen.dart     Explore
    post_screen.dart        Post
    chat_screen.dart        Swaps (Requests + Messages) and the chat screen
    profile_screen.dart     Profile
test/widget_test.dart       23 widget tests driving the real app and real data
```

## Data-driven by design

Nothing is hard-coded in the UI. `AppState.load()` reads
`assets/mock_data.json` once at start-up through `rootBundle`. The file holds:

* `categories`, `currentUser`, `peers` (18), `posts` (12), `requests` (4), `chats` (3)
* `templates`: the sentences the app generates (swap request message, "swap
  accepted" opener, post description) with `{name}`, `{skill}` placeholders
* `autoReplies`: what a mock peer answers after you send a chat message

Change the JSON and the app changes, without touching Dart code.

## Run it

```bash
flutter pub get
flutter run                      # any connected Android device or emulator
```

## Build the APK

```bash
flutter build apk --release
# -> build/app/outputs/flutter-apk/app-release.apk
```

The release build is signed with the debug key, which is fine for sideloading
onto a phone (enable *Install unknown apps* for your file manager or browser).
The first Android build also downloads the Android NDK through `sdkmanager`
(about 750 MB); later builds are much faster.

## Quality checks

```bash
flutter analyze        # no issues
flutter test           # 23 tests
```

The tests load the real asset bundle and the real Poppins font, so text is
measured like on a phone. They cover the main flows (filter, like, request,
accept/decline, post, chat, theme switch, back button), a set of regression
tests for bugs found in review, and an overflow sweep of every screen at
320 x 640 dp in light and dark mode.

## Known limitations (by design)

* Offline demo: data lives in memory and resets when the app restarts.
* Peers answer chat messages with canned replies from the JSON file.
* Requests you send are never answered; they stay under *Sent* until cancelled.
* The `package:flutter/material.dart` import is deprecated in Flutter 3.50 in
  favour of `material_ui`. It is kept on purpose to stay within the "only
  `provider` and `google_fonts`" dependency rule; the analyzer is configured
  to ignore that single deprecation.
