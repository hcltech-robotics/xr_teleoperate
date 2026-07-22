#!/usr/bin/env bash
# gen_cert.sh — one-shot self-signed TLS certificate for the televuer WebXR server.
#
# WebXR (Meta Quest 3, PICO, etc.) only runs in a secure context, so the Vuer
# server at https://<HOST_IP>:8012 needs a certificate. This script generates a
# self-signed cert (with this host's LAN IP baked into the SAN) and writes it to
#   ~/.config/xr_teleoperate/{cert,key}.pem
# which televuer auto-discovers — no env vars, no copying, no manual openssl steps.
#
# Usage:
#   scripts/gen_cert.sh                  # auto-detects this host's LAN IP
#   scripts/gen_cert.sh 192.168.123.2    # add extra IP(s)/hostname(s) to the cert
#
# Note: on the Quest 3 browser you still get a one-time "connection not secure"
# warning the first time you open the page — tap Advanced -> Proceed. That is
# expected for any self-signed cert.
set -euo pipefail

OUT_DIR="${XR_TELEOP_CERT_DIR:-$HOME/.config/xr_teleoperate}"
mkdir -p "$OUT_DIR"

# SAN entries: always localhost + loopback, plus the auto-detected LAN IP,
# plus anything passed as an argument (IPs -> IP:, everything else -> DNS:).
declare -a SAN=("DNS:localhost" "IP:127.0.0.1")

host_ip="$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{print $7; exit}' || true)"
if [ -n "${host_ip:-}" ]; then
    SAN+=("IP:$host_ip")
fi

for extra in "$@"; do
    if [[ "$extra" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        SAN+=("IP:$extra")
    else
        SAN+=("DNS:$extra")
    fi
done

san_str="$(IFS=,; echo "${SAN[*]}")"

openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -keyout "$OUT_DIR/key.pem" -out "$OUT_DIR/cert.pem" \
    -subj "/CN=hcltech-xr-teleoperate" \
    -addext "subjectAltName=${san_str}"

chmod 600 "$OUT_DIR/key.pem"

echo "Wrote:"
echo "  $OUT_DIR/cert.pem"
echo "  $OUT_DIR/key.pem"
echo "SAN: ${san_str}"
echo
echo "televuer discovers these automatically. If ufw is enabled, open the port:"
echo "  sudo ufw allow 8012"
