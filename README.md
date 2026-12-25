<img src="docs/icon.png" width="72" alt="">

# CrisisNet

Disaster alerts for the area around you, passed from phone to phone when the
network is down. An Android app built with Flutter.

<p>
  <img src="docs/screenshots/alerts.png" width="24%" alt="Alert list with a chart showing the distance and direction of each alert">
  <img src="docs/screenshots/detail.png" width="24%" alt="A flood alert with five steps to take">
  <img src="docs/screenshots/map.png" width="24%" alt="Map of the coast around Mangaluru with three alerts">
  <img src="docs/screenshots/alerts-dark.png" width="24%" alt="Alert list in the dark theme">
</p>

*Screenshots use sample data.*

**[Download the latest release](https://github.com/1-basil/crisisNet/releases/latest)**

> CrisisNet is a student project and not an official warning service. Always
> follow your local authorities.

## What it does

- **Reads public hazard feeds.** Earthquakes from
  [USGS](https://earthquake.usgs.gov/), and cyclones, floods, fires, volcanoes
  and droughts from [GDACS](https://www.gdacs.org/). No account or key needed.
- **Tells you how far and which way.** Every alert shows its distance and
  bearing. The chart and the map ship with the app and need no connection.
- **Sounds an alarm for what is close.** You choose the radius, from 25 to
  1000 km.
- **Passes alerts on without internet.** Phones running CrisisNet find each
  other over Bluetooth and Wi-Fi and relay alerts up to five hops.
- **Says what to do.** Each hazard has short safety steps stored on the phone.
- **Lets authorities publish alerts**, if you connect your own Firebase project.

## Limits worth knowing

- Feeds are checked while the app is open. There is no background polling, so
  with the app closed only Firebase push can reach you.
- The mesh works between phones that both have CrisisNet open.
- Mesh alerts are not signed. They are shown as "Not verified", because a
  nearby phone could send anything.
- The built-in map shows coasts, water and towns, not streets. "Open in maps"
  on an alert hands over to your maps app.
- Only Android is supported. The folders for other platforms are Flutter's
  defaults.

## Run it

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.38 or newer
and JDK 17 or newer.

```bash
git clone https://github.com/1-basil/crisisNet.git
cd crisisNet
flutter run
```

That is all for the public feeds and the mesh.

### Optional services

Copy `.env.example` to `.env`, fill in what you have, and run:

```bash
flutter run --dart-define-from-file=.env
```

These values end up inside the APK, where anyone can read them. Never put
server credentials there.

For Firebase, also:

1. Add an Android app with the id `com.example.crisisnet` and put its
   `google-services.json` in `android/app/`.
2. Turn on email and password sign-in, and Firestore.
3. Deploy the access rules with `firebase deploy --only firestore:rules`.
   Without them, people could give themselves the authority role.
4. To let someone publish alerts, set `role` to `authority` on their document
   in `users`, in the Firebase console.

### Release builds

Create `android/key.properties` with `storeFile`, `storePassword`, `keyAlias`
and `keyPassword`. Without it, release builds use the debug key.

```bash
flutter build apk --release --split-per-abi
```

## How it fits together

```
USGS, GDACS, OpenWeather ─┐
Firebase (optional) ──────┼─> AlertManager ─> saved on the phone ─> screens
Nearby phones ────────────┘        │
        ^                          ├─> alarm, if it is close to you
        └──────────────────────────┘
```

| Folder | Contents |
| --- | --- |
| `lib/services` | Feeds, mesh, storage, notifications. `alert_rules.dart`, `feed_parsers.dart` and `mesh_router.dart` hold the logic and have no plugin code in them |
| `lib/providers` | The state the screens read |
| `lib/screens`, `lib/widgets`, `lib/theme` | The interface |
| `test` | Unit and screen tests, with fixtures from the real feeds |
| `tool` | Scripts that make the icons, the map data and the screenshots |

```bash
flutter analyze
flutter test
flutter test tool/screenshots.dart   # redraws docs/screenshots
```

## About

Made by Team CodeBlaze at St Joseph Engineering College for problem statement
CS04DS.
[Presentation](https://www.canva.com/design/DAG_6UUWjXs/nRSGs6jHM9kBZit6LQMA6w/view?utm_content=DAG_6UUWjXs&utm_campaign=designshare&utm_medium=link2&utm_source=uniquelinks&utlId=h3fdf2dd26e),
[demo video](https://drive.google.com/file/d/1fBnm0ESRg4xifXaZTWQ7eq5YHOcjxtFs/view?usp=drive_link)
(both show version 1.0).

[MIT licence](LICENSE). Barlow is used under the
[SIL Open Font License](assets/fonts/Barlow-OFL.txt). The map is made with
[Natural Earth](https://www.naturalearthdata.com/).
