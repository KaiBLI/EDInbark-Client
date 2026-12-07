#!/usr/bin/env bash
# Builds the web client and serves it on this Debian box with Caddy, over HTTP and
# HTTPS. Caddy also forwards the EDInbark API (/ensembles, /api) so the app and the
# API share one origin: no server URL needed in the app, no mixed-content blocking.
#
# HTTPS uses Caddy's own local CA. Phones must trust it once: the script prints
# where to download it (http://<this box>:<HTTP_PORT>/edinbark-ca.crt).
#
# Run from a checkout of EDInbark-Client, as a normal user with sudo rights:
#   web/deploy/install-debian.sh
# Run it again after `git pull` to update.
#
# Settings (environment variables):
#   HTTP_PORT       default 8080
#   HTTPS_PORT      default 8443
#   DIRECTORY_URL   ensemble directory, default http://127.0.0.1:9001
#   STREAM_URL      stream server,      default http://127.0.0.1:9002
#   EXTRA_HOSTS     more names for the certificate, space separated (e.g. "radio.lan")
#   WEB_ROOT        default /var/www/edinbark-client
#
# Replaces /etc/caddy/Caddyfile (a backup is kept): Caddy on this box is used for
# the web client only.

set -euo pipefail

HTTP_PORT="${HTTP_PORT:-8080}"
HTTPS_PORT="${HTTPS_PORT:-8443}"
DIRECTORY_URL="${DIRECTORY_URL:-http://127.0.0.1:9001}"
STREAM_URL="${STREAM_URL:-http://127.0.0.1:9002}"
EXTRA_HOSTS="${EXTRA_HOSTS:-}"
WEB_ROOT="${WEB_ROOT:-/var/www/edinbark-client}"

CADDYFILE=/etc/caddy/Caddyfile
MARKER="# managed by EDInbark-Client web/deploy/install-debian.sh"
CA_DIR=/var/lib/caddy/.local/share/caddy/pki/authorities/local

WEB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

log() { printf '\n==> %s\n' "$*"; }

if [[ $EUID -eq 0 ]]; then
    echo "Run as a normal user with sudo rights: the build should not run as root." >&2
    exit 1
fi

# --- packages ----------------------------------------------------------------

need=()
command -v caddy >/dev/null || need+=(caddy)
command -v rsync >/dev/null || need+=(rsync)
if ! command -v npm >/dev/null && ! command -v bun >/dev/null; then
    need+=(nodejs npm)
fi
if ((${#need[@]})); then
    log "Installing ${need[*]}"
    sudo apt-get update
    sudo apt-get install -y "${need[@]}"
fi

# --- build -------------------------------------------------------------------

log "Building the web client"
cd "$WEB_DIR"
if command -v npm >/dev/null; then
    npm install --no-audit --no-fund
    npm run build
else
    bun install
    bun run build
fi

log "Copying it to $WEB_ROOT"
sudo mkdir -p "$WEB_ROOT"
sudo rsync -a --delete dist/ "$WEB_ROOT/"

# --- Caddy ---------------------------------------------------------------------

# HTTPS site addresses: every IPv4 address of this box, its hostname, EXTRA_HOSTS.
# Phones connecting by IP send no SNI: Caddy then picks the certificate by IP.
names=(localhost "$(hostname)")
for ip in $(hostname -I); do
    [[ $ip == *:* ]] && continue # IPv6
    names+=("$ip")
done
for h in $EXTRA_HOSTS; do names+=("$h"); done

sites=""
for n in "${names[@]}"; do
    sites+="${sites:+, }https://$n:$HTTPS_PORT"
done

if [[ -f $CADDYFILE ]] && ! grep -qF "$MARKER" "$CADDYFILE"; then
    backup="$CADDYFILE.bak-$(date +%Y%m%d-%H%M%S)"
    log "Backing up the existing Caddyfile to $backup"
    sudo cp "$CADDYFILE" "$backup"
fi

log "Writing $CADDYFILE"
tmp="$(mktemp)"
cat >"$tmp" <<EOF
$MARKER
# Edit the settings and re-run the script instead of editing this file.

{
	http_port $HTTP_PORT
	https_port $HTTPS_PORT
	# HTTP stays usable: phones that don't trust the local CA yet
	auto_https disable_redirects
}

(edinbark) {
	encode gzip

	# EDInbark API, same origin as the app
	handle /ensembles* {
		reverse_proxy $DIRECTORY_URL
	}
	handle /api/* {
		# audio and event streams: pass data on immediately
		reverse_proxy $STREAM_URL {
			flush_interval -1
		}
	}

	# Caddy's local root CA, for phones to install
	handle /edinbark-ca.crt {
		root * $CA_DIR
		rewrite * /root.crt
		header Content-Type application/x-x509-ca-cert
		file_server
	}

	handle {
		root * $WEB_ROOT
		file_server
	}
}

http://:$HTTP_PORT {
	import edinbark
}

$sites {
	tls internal
	import edinbark
}
EOF

caddy adapt --config "$tmp" --adapter caddyfile >/dev/null
sudo install -m 644 "$tmp" "$CADDYFILE"
rm -f "$tmp"

log "Starting Caddy"
sudo systemctl enable caddy >/dev/null 2>&1 || true
sudo systemctl reload-or-restart caddy

# wait for the local CA to exist (created with the first certificate)
for _ in $(seq 1 20); do
    sudo test -f "$CA_DIR/root.crt" && break
    sleep 0.5
done

# --- done --------------------------------------------------------------------

ip="$(hostname -I | awk '{print $1}')"
cat <<EOF

Done. On a phone:

  HTTP:   http://$ip:$HTTP_PORT/
  HTTPS:  https://$ip:$HTTPS_PORT/   (after installing the CA below)

Trust the HTTPS certificate once per phone - download the CA over HTTP:
  http://$ip:$HTTP_PORT/edinbark-ca.crt
  iPhone:  open it in Safari, allow the profile, then Settings > General > VPN &
           Device Management > install it, and Settings > General > About >
           Certificate Trust Settings > turn on "Caddy Local Authority".
  Android: Settings > Security > Encryption & credentials > Install a certificate >
           CA certificate.

The app is served with the API on the same origin: leave its server URL empty.
API upstreams: ensembles -> $DIRECTORY_URL, api -> $STREAM_URL
EOF

if command -v ufw >/dev/null && sudo ufw status | grep -q "Status: active"; then
    echo
    echo "ufw is active: allow the ports with"
    echo "  sudo ufw allow $HTTP_PORT/tcp && sudo ufw allow $HTTPS_PORT/tcp"
fi
