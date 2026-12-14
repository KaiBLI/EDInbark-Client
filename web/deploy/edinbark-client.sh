#!/usr/bin/env bash
# Runs the EDInbark stream server (audio encoding) and the web client (Caddy) in the
# foreground, for systemd: see edinbark-client.service. Stops both when either one
# exits, so systemd restarts them together.
#
# The web client must be built first:
#   SYSTEM_CADDY=no web/deploy/install-debian.sh
# The stream server must be installed (EDInbark `make install`), with ffmpeg.
#
# Caddy serves the app over HTTP and HTTPS and forwards, on the same origin:
#   /ensembles -> DIRECTORY_URL (the ensemble directory, may be another box)
#   /api       -> the stream server started here
#
# Settings (environment variables):
#   HTTP_PORT       default 8080
#   HTTPS_PORT      default 8443 (ports below 1024 need CAP_NET_BIND_SERVICE)
#   DIRECTORY_URL   ensemble directory, default http://127.0.0.1:9001
#   EXTRA_HOSTS     more names for the certificate, space separated (e.g. "radio.lan")
#   WEB_ROOT        built web client, default /var/www/edinbark-client
#   LOGO_DIR        logo for all devices: logo.svg/.png/.webp/.jpg/.jpeg in this
#                   folder, default /etc/edinbark-client
#   STATE_DIR       Caddy's data (local CA, certificates). Default: systemd's
#                   StateDirectory, else ~/.local/share/edinbark-client
#   STREAM_SERVER   stream server binary, default edinbark-stream-server from PATH
#                   or ~/.cargo/bin
#   STREAM_PORT     stream server port, default 9002 (listens on 127.0.0.1 only)
#   STREAM_ALLOW    EDI hosts the stream server may connect to, space separated.
#                   Set it: empty means any host.
#   STREAM_BITRATE  AAC bitrate in kbit/s, default 128
#   STREAM_ARGS     more stream server options
#   FFMPEG          ffmpeg binary, default ffmpeg

set -euo pipefail

HTTP_PORT="${HTTP_PORT:-8080}"
HTTPS_PORT="${HTTPS_PORT:-8443}"
DIRECTORY_URL="${DIRECTORY_URL:-http://127.0.0.1:9001}"
EXTRA_HOSTS="${EXTRA_HOSTS:-}"
WEB_ROOT="${WEB_ROOT:-/var/www/edinbark-client}"
STATE_DIR="${STATE_DIR:-${STATE_DIRECTORY:-$HOME/.local/share/edinbark-client}}"
STREAM_PORT="${STREAM_PORT:-9002}"
STREAM_ALLOW="${STREAM_ALLOW:-}"
STREAM_BITRATE="${STREAM_BITRATE:-128}"
STREAM_ARGS="${STREAM_ARGS:-}"
FFMPEG="${FFMPEG:-ffmpeg}"

STREAM_URL="http://127.0.0.1:$STREAM_PORT"
# Caddy's storage, kept apart from the system Caddy's
export XDG_DATA_HOME="$STATE_DIR/data" XDG_CONFIG_HOME="$STATE_DIR/config"
CA_DIR="$XDG_DATA_HOME/caddy/pki/authorities/local"

# shellcheck source=caddyfile.sh
source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/caddyfile.sh"

log() { printf '[edinbark-client] %s\n' "$*" >&2; }
fail() { log "$*"; exit 1; }

# --- checks ------------------------------------------------------------------

if [[ -z ${STREAM_SERVER:-} ]]; then
    STREAM_SERVER="$(command -v edinbark-stream-server || true)"
    [[ -z $STREAM_SERVER && -x $HOME/.cargo/bin/edinbark-stream-server ]] &&
        STREAM_SERVER="$HOME/.cargo/bin/edinbark-stream-server"
fi
[[ -n $STREAM_SERVER && -x $STREAM_SERVER ]] ||
    fail "edinbark-stream-server not found: install it (EDInbark: make install) or set STREAM_SERVER"
command -v "$FFMPEG" >/dev/null || fail "ffmpeg not found: sudo apt-get install ffmpeg, or set FFMPEG"
command -v caddy >/dev/null || fail "caddy not found: sudo apt-get install caddy"
[[ -f $WEB_ROOT/index.html ]] ||
    fail "no web client in $WEB_ROOT: build it with SYSTEM_CADDY=no web/deploy/install-debian.sh"

# --- Caddyfile ---------------------------------------------------------------

mkdir -p "$STATE_DIR"
caddyfile="$STATE_DIR/Caddyfile"
edinbark_caddyfile "# written by edinbark-client.sh on every start: change its settings instead" \
    "	# runs next to (or instead of) the system Caddy: no admin API, own trust store
	admin off
	skip_install_trust" >"$caddyfile"
caddy validate --config "$caddyfile" --adapter caddyfile >/dev/null 2>&1 ||
    caddy validate --config "$caddyfile" --adapter caddyfile # show the error

# --- run ---------------------------------------------------------------------

stream_args=(--host 127.0.0.1 --port "$STREAM_PORT" --ffmpeg "$FFMPEG" --bitrate "$STREAM_BITRATE")
for h in $STREAM_ALLOW; do stream_args+=(--allow "$h"); done
# shellcheck disable=SC2206 # split on purpose
stream_args+=($STREAM_ARGS)
[[ -z $STREAM_ALLOW ]] &&
    log "warning: STREAM_ALLOW is empty, clients can make the stream server connect to any host"

pids=()
stop() {
    trap - TERM INT
    kill -TERM "${pids[@]}" 2>/dev/null || true
    wait "${pids[@]}" 2>/dev/null || true
}
trap 'log "stopping"; stop; exit 0' TERM INT

log "stream server on $STREAM_URL: $STREAM_SERVER ${stream_args[*]}"
"$STREAM_SERVER" "${stream_args[@]}" &
pids+=($!)

log "web client on http://:$HTTP_PORT and https://:$HTTPS_PORT, ensembles from $DIRECTORY_URL"
caddy run --config "$caddyfile" --adapter caddyfile &
pids+=($!)

# whichever exits first takes the other one down; systemd restarts both
set +e
wait -n
status=$?
log "a service exited (status $status), stopping the other"
stop
exit $((status == 0 ? 1 : status))
