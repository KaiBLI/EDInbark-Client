# EDInbark for Android

Kotlin + Jetpack Compose app, Android 8.0+ (API 26). Playback runs in a Media3
`MediaSessionService` with ExoPlayer, so it keeps going in the background and shows a
media notification and lock-screen controls. The service follows the current service's
live events and puts the DL text and slideshow into the session metadata, which both the
notification and the app show. Next / previous step through the ensemble's services.

## Building

Open the `android/` folder in Android Studio, or from the command line with JDK 17:

```shell
cd android
gradle wrapper --gradle-version 8.11.1   # once: creates ./gradlew (commit it)
./gradlew assembleDebug                  # app/build/outputs/apk/debug/
```

The Gradle wrapper is not committed yet (it includes a binary jar that has to be
generated). CI uses Gradle 8.11.1 directly. Once you've created the wrapper, commit it
and switch CI to `./gradlew`.

## Layout

| Path | |
|---|---|
| `data/` | API types, client, settings |
| `playback/PlaybackService.kt` | ExoPlayer, media session, reconnecting, live events → metadata |
| `playback/MediaItems.kt` | station → MediaItem |
| `ui/` | Compose UI, view model, player state (via `MediaController`) |

## Server address

Use the EDInbark web UI's address. Plain HTTP is allowed
([network_security_config.xml](app/src/main/res/xml/network_security_config.xml)).
For the HTTPS port, install the server's self-signed certificate on the device
(Settings → Security → Install certificate): user-installed CAs are trusted.

## Next

- Android Auto: switch to `MediaLibraryService` with a browsable tree (ensembles →
  services) and declare `automotive_app_desc`.
- Release signing.
