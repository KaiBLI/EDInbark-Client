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

## Hosting on a Debian box (HTTP + HTTPS)

[deploy/install-debian.sh](deploy/install-debian.sh) builds the app and serves it with
Caddy on HTTP (8080) and HTTPS (8443). The same Caddy forwards `/ensembles` and `/api` to
the EDInbark services, so the app works with an empty server URL:

```shell
git clone https://github.com/KaiBLI/EDInbark-Client.git
cd EDInbark-Client
web/deploy/install-debian.sh
```

- Run it as a normal user with sudo rights. It installs `caddy`, `rsync`, and
  `nodejs`/`npm` if neither npm nor bun is present (Debian 12+). Run it again after
  `git pull` to update.
- By default the EDInbark ensemble directory (`127.0.0.1:9001`) and stream server
  (`127.0.0.1:9002`) are expected on the **same box**. For another box, set
  `DIRECTORY_URL` / `STREAM_URL`, and start those services with `--host 0.0.0.0`.
- Other ports: `HTTP_PORT=80 HTTPS_PORT=443 web/deploy/install-debian.sh`. Don't use
  ports the EDInbark web UI already uses (80/443 or 3001/3443).
- HTTPS uses Caddy's local CA. Each phone installs it once from
  `http://<box>:8080/edinbark-ca.crt`; the script prints the steps. Installing the app
  on the home screen (PWA) needs HTTPS.
- It replaces `/etc/caddy/Caddyfile`, keeping a backup.

### With the stream server, as one systemd service

When EDInbark runs on another box but the stream server (audio encoding) should run
here, [deploy/edinbark-client.sh](deploy/edinbark-client.sh) runs both the stream server
and the web client (its own Caddy) in the foreground, for
[deploy/edinbark-client.service](deploy/edinbark-client.service). If either one stops,
both are stopped and systemd restarts them.

```shell
# once: EDInbark's `make install` (edinbark-stream-server), and ffmpeg
SYSTEM_CADDY=no web/deploy/install-debian.sh     # build; again after git pull
sed -e "s|@USER@|$USER|" -e "s|@REPO@|$PWD|" web/deploy/edinbark-client.service |
  sudo tee /etc/systemd/system/edinbark-client.service
sudo systemctl edit edinbark-client               # DIRECTORY_URL, STREAM_ALLOW, ...
sudo systemctl daemon-reload && sudo systemctl enable --now edinbark-client
journalctl -u edinbark-client -f
```

- The unit's `DIRECTORY_URL` is the EDInbark web UI, `https://10.3.70.181`, which
  forwards `/ensembles` to its ensemble directory. Its self-signed certificate is
  accepted. The stream server listens on `127.0.0.1` only.
- Leave the server URL in the app's settings empty: `/api` (audio) must go to the stream
  server on this box, not to the EDInbark server.
- Set `STREAM_ALLOW` to the EDI hosts the directory lists. Without it, anyone who can
  reach the app can make the stream server connect to any host.
- It uses the same ports as the system Caddy, and stops `caddy.service` when it starts
  (`Conflicts=`). Disable that one: `sudo systemctl disable caddy`. Its CA is separate,
  so phones trust it again from `http://<box>:8080/edinbark-ca.crt`.
- All settings are listed at the top of the script.

### Logo

To show a logo at the top of the page on all devices, put it on the box as
`/etc/edinbark-client/logo.png` (or `.svg`, `.webp`, `.jpg`, `.jpeg`). Both Caddy setups
serve it at `/logo`. You can replace it at any time without a restart; phones show it
after the page is reloaded.

```shell
sudo install -D -m 644 my-logo.png /etc/edinbark-client/logo.png
```

A logo uploaded in the app's settings (⚙) replaces it on that device only. A different
folder: `LOGO_DIR`, then run the deploy script again or restart the service.

## Hosting elsewhere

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
