# EDInbark Client

Mobile clients for [EDInbark](https://github.com/KaiBLI/EDInbark): listen to the DAB / DAB+
services of an EDInbark server on a phone, with Dynamic Label (DL) text, slideshow (SLS)
images and lock-screen controls.

| Client | Stack | Folder |
|---|---|---|
| Web (mobile-friendly PWA) | Vue 3, TypeScript, Vite | [web/](web/) |
| iOS (CarPlay later) | SwiftUI, AVPlayer | [ios/](ios/) |
| Android (Android Auto later) | Kotlin, Jetpack Compose, Media3 | [android/](android/) |

All three are thin clients for the same HTTP API, described in
[api/openapi.yaml](api/openapi.yaml). The server does all DAB work (EDI parsing,
decoding) and sends plain AAC audio plus JSON metadata, so the clients need no DAB
code and no decoders.

## How it fits together

```
 DAB mux ──EDI──▶ EDInbark server ──HTTP──▶ these clients
                  ├─ ensemble directory    GET /ensembles
                  └─ stream server         GET /api/v1/...  (AAC stream, SSE events, images)
```

A client is configured with one **server URL**: the EDInbark web UI's address
(e.g. `https://10.3.70.181:3443`). Its dev server proxies `/ensembles` to the ensemble
directory and `/api` to the stream server.

## Licensing: keep this repository clean

This repository is MIT-licensed. EDInbark itself is GPLv2. The clients only talk to
EDInbark over the network, so they are separate works. That stays true only if no
code from the EDInbark repository comes here:

- Write client code against [api/openapi.yaml](api/openapi.yaml) and public
  documentation (ETSI specs, platform docs), not by porting EDInbark's Vue or Rust code.
- Don't add GPL dependencies (e.g. faad2). The clients don't need any decoders.

## Building

See each client's README. CI ([.github/workflows/](.github/workflows/)) builds all three
on every push; iOS builds on a macOS runner.

## Server requirements

- EDInbark with the stream server (`edinbark-stream-server`), and `ffmpeg` on the server.
- Plain HTTP works on a LAN. iOS and Android apps allow it, browsers only for a web
  client that is itself served over HTTP. For use away from home, reach the server
  over a VPN (e.g. Tailscale or WireGuard) rather than exposing it.

## AI Disclosure
AI was used for this. Don't @ me over it. I made this for my own personal use and I don't believe in gatekeeping or vaulting stuff. So it's up here. Use it or don't, I really don't give a damn. This is distributed under the MIT license to be compatible with Apple iOS App Store Terms. My hairbrained scheme was to get a CarPlay app to provide a DAB-like interface for my US vehicle using real ensembles. I am not a coder, no one would code this, I don't intend or want to make money from this, I do not claim to be something that I am not. While this is under the MIT license and you are free to use this in any way the license permits, however, I ask with absolutely no force of anything to not use this to contaminate existing FOSS projects. I have not reviewed this code, I have no idea what I am doing. It's provided without warranty, and I cannot warrant for the code's quality, if any. Use it at your own risk. 
