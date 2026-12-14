# Sourced by install-debian.sh and edinbark-client.sh: prints the Caddyfile that serves
# the web client and forwards the EDInbark API (/ensembles, /api) on the same origin.
#
# edinbark_caddyfile <first line> [global option lines]
# Reads: HTTP_PORT HTTPS_PORT DIRECTORY_URL STREAM_URL WEB_ROOT CA_DIR EXTRA_HOSTS

edinbark_caddyfile() {
    local header="$1" global_extra="${2:-}"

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
}
