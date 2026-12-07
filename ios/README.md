# EDInbark for iOS

SwiftUI app, iOS 17+. Plays a service with AVPlayer and keeps playing when the phone is
locked (background audio). The lock screen and Control Center show the DL text and
slideshow image. Next / previous (also on headphones and in the car) step through the
ensemble's services.

## Building

Needs a Mac with Xcode 16 and [XcodeGen](https://github.com/yonaskolb/XcodeGen). The
Xcode project is generated from [project.yml](project.yml) and not committed:

```shell
brew install xcodegen
cd ios
xcodegen generate
open EDInbark.xcodeproj
```

To run on a device, set your team (Signing & Capabilities, or `DEVELOPMENT_TEAM` in
`project.yml`) and change the bundle ID if `io.github.kaibli.edinbark` is taken in your
account.

## Layout

| Path | |
|---|---|
| `EDInbark/API/` | API types, client, server-sent events parser |
| `EDInbark/Player/Player.swift` | playback, audio session, Now Playing, remote commands |
| `EDInbark/Views/` | ensemble list, service list, mini player, Now Playing, settings |

## Server address

Use the EDInbark web UI's **HTTP** address (e.g. `http://10.3.70.181:3001`). The app
allows plain HTTP (`NSAllowsArbitraryLoads`; App Review may ask why: it's for
self-hosted servers). Its HTTPS port uses a self-signed certificate, which iOS rejects.

## Next

- CarPlay: an audio app scene (`CPTemplateApplicationSceneDelegate`) with list and Now
  Playing templates. Needs the `com.apple.developer.carplay-audio` entitlement from Apple.
- App icon: add a 1024×1024 PNG to `Assets.xcassets/AppIcon.appiconset`.
- Unit tests (SSE parser, model decoding).
