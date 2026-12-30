<p align="center">
  <img src="Yolvakti/Assets.xcassets/AppIcon.appiconset/256.png" width="128" alt="Yolvakti icon">
</p>

<h1 align="center">Yolvakti</h1>

<p align="center">A Mac menu bar app that tells you when your drive gets shorter.</p>

<p align="center">
  <a href="https://github.com/nurettinbas/yolvakti/actions/workflows/tests.yml"><img src="https://github.com/nurettinbas/yolvakti/actions/workflows/tests.yml/badge.svg?branch=main" alt="Test status"></a>
</p>

<p align="center">
  <img src="docs/panel.png" width="324" alt="Yolvakti panel: travel time, monitoring button and alert threshold">
  <img src="docs/settings.png" width="324" alt="Yolvakti settings: route, days and hours">
</p>

Choose where you are going and how short the drive should be before you leave. Yolvakti watches the traffic for you and sends a notification when the travel time drops to your threshold or below.

The name comes from the Turkish *yol* (road) and *vakti* (time): time to hit the road.

## Features

- Current travel time in the menu bar
- Measures from your current location or any place you choose
- Click the notification to open the driving route in Apple Maps
- Custom monitoring days, hours and frequency (every 3 to 15 minutes)
- Small and medium desktop widgets
- Liquid Glass interface
- English, Turkish, German and Spanish; follows your Mac’s language and falls back to English

You are notified once the travel time has been at or below the threshold for **two readings in a row**, and only **once per monitoring window**. Nothing is measured while your Mac is asleep.

## Requirements

- macOS 26 or later
- Xcode 26 or later to build

## Installation

There is no prebuilt download; you build the app from source. In the project folder:

```bash
xcodebuild -project Yolvakti.xcodeproj -scheme Yolvakti -configuration Release -derivedDataPath build build
```

Then move `build/Build/Products/Release/Yolvakti.app` to your Applications folder and open it.

### Building with your own signature

By default the app is signed locally, which needs no developer account. The app works this way, but **the widget shows no data**, because macOS requires a team signature for the two to share data. To use the widget, create a file named `Signing.local.xcconfig` in the project folder:

```
CODE_SIGN_IDENTITY = Apple Development
DEVELOPMENT_TEAM = YOUR_TEAM_ID
YOLVAKTI_BUNDLE_ID = com.example.yolvakti
YOLVAKTI_GROUP_ID = $(DEVELOPMENT_TEAM).$(YOLVAKTI_BUNDLE_ID)
YOLVAKTI_ENTITLEMENTS = -Group
```

This file is listed in `.gitignore` and never enters the repository.

## Privacy

- Your location is not tracked; it is read only when measuring and is not saved.
- The start and destination are sent to Apple Maps to calculate the travel time. There is no other server, analytics or advertising.
- Your places, settings and last reading are stored only on your Mac.
- The app runs in the App Sandbox and asks only for network, location and notification access.

## Project structure

| Folder | Contents |
|---|---|
| `Yolvakti/` | Menu bar app |
| `YolvaktiWidget/` | Widget; makes no network requests, shows the last reading |
| `YolvaktiCore/` | Measuring, scheduling and the alert rule |
| `Config/` | Info.plist and entitlement files |
| `Tools/` | Logo and icon generator: `swift Tools/MakeIcons.swift` |
| `docs/logo/` | iOS icon (1024 px) and GitHub preview image |

`YolvaktiCore` also contains Google Routes support, which is turned off in the app. If you enable it, do not put an API key in the code or the app bundle.

## Adding a language

Texts live in the `.lproj` folders inside `Yolvakti/` and `YolvaktiWidget/`. To add a language, copy the `en.lproj` folder in both places, translate the values, and add the language code to `knownRegions` in the project.

## Tests

```bash
cd YolvaktiCore && swift test
```

The same tests and a clean build of the app run on GitHub Actions for every push and pull request.

Set the `YOLVAKTI_LIVE=1` environment variable to also fetch a real travel time from Apple.

## Contributing

Open an issue for bugs and ideas, or a pull request for changes. When sharing screenshots, make sure your home or work address is not visible. Please report security vulnerabilities privately through the repository’s **Security** tab instead of a public issue.

## License

[MIT](LICENSE)
