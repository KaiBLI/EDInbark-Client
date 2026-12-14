# Sourced by install-debian.sh and edinbark-client.sh: prints the Caddyfile that serves
# the web client and forwards the EDInbark API (/ensembles, /api) on the same origin.
#
# edinbark_caddyfile <first line> [global option lines]
# Reads: HTTP_PORT HTTPS_PORT DIRECTORY_URL STREAM_URL WEB_ROOT CA_DIR EXTRA_HOSTS
#        LOGO_DIR (default /etc/edinbark-client: logo.svg, .png, .webp, .jpg or .jpeg)

edinbark_caddyfile() {
    local header="$1" global_extra="${2:-}"
    local logo_dir="${LOGO_DIR:-/etc/edinbark-client}"

    # HTTPS site addresses: every IPv4 address of this box, its hostname, EXTRA_HOSTS.
    # Phones connecting by IP send no SNI: Caddy then picks the certificate by IP.
    local names=(localhost "$(hostname)") ip h n sites=""
    for ip in $(hostname -I); do
        [[ $ip == *:* ]] && continue # IPv6
        names+=("$ip")
    done
    for h in ${EXTRA_HOSTS:-}; do names+=("$h"); done
    for n in "${names[@]}"; do
        sites+="${sites:+, }https://$n:$HTTPS_PORT"
    done

    # The directory may be reached through the EDInbark web UI (e.g. https://10.3.70.181),
    # which forwards /ensembles and uses a self-signed certificate: don't verify it,
    # and send the upstream's own Host so its dev server accepts the request.
    local directory_proxy="reverse_proxy $DIRECTORY_URL"
    if [[ $DIRECTORY_URL == https://* ]]; then
        directory_proxy+=" {
			header_up Host {upstream_hostport}
			transport http {
				tls_insecure_skip_verify
			}
		}"
    fi

    cat <<EOF
$header

{
	http_port $HTTP_PORT
	https_port $HTTPS_PORT
	# HTTP stays usable: phones that don't trust the local CA yet
	auto_https disable_redirects
$global_extra
}

(edinbark) {
	encode gzip

	# EDInbark API, same origin as the app
	handle /ensembles* {
		$directory_proxy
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

	# logo for all devices: the first of these files in LOGO_DIR, 404 if none.
	# Replace it any time, no restart needed; no-cache makes browsers check for changes.
	handle /logo {
		root * $logo_dir
		try_files /logo.svg /logo.png /logo.webp /logo.jpg /logo.jpeg
		header Cache-Control no-cache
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
}
