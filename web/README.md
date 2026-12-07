# EDInbark web client

A mobile-friendly web app (installable as a PWA) for an EDInbark server. It lists the
ensembles and services, plays a service and shows its DL text and slideshow. Lock-screen
controls come from the Media Session API; next / previous step through the services.

## Development

```shell
npm install          # or: bun install
EDINBARK_SERVER=http://10.3.70.181:3001 npm run dev
```

The dev server proxies `/ensembles` and `/api` to `EDINBARK_SERVER`, so the app needs
no server URL. Open it on a phone with the "Network" address Vite prints.

```shell
npm run build        # type check + production build into dist/
```

## Hosting

`dist/` is static. Either:

- serve it from the EDInbark server's origin (same host as `/ensembles` and `/api`),
  and leave the server URL empty in the app; or
- host it anywhere and set the server URL in the app's settings (⚙). The stream server
  and the ensemble directory allow cross-origin requests. A page served over HTTPS can
  only use an HTTPS server.

## Known limits

- iOS Safari stops a web page's audio some time after the phone is locked. The native
  iOS app is the fix for that.
- No offline support (service worker) yet: there is nothing useful to show offline.
- Icons are SVG only. iOS needs a PNG `apple-touch-icon` for a proper home-screen icon.
