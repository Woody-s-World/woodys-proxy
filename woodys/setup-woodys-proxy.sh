#!/usr/bin/env bash
# Installs woodys-proxy (CLIProxyAPI for Woodys Workers' chat replies) as its own user and service, on 127.0.0.1:8317.
# Run from a checkout of woodys-proxy, as root:   sudo woodys/setup-woodys-proxy.sh
# Safe to run again: it rebuilds and reinstalls the binary, keeps the config and its key, and keeps the sign-ins.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo $0" >&2; exit 1; }
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/.." && pwd)"
user=woody-proxy
home=/var/lib/woodys-proxy
etc=/etc/woodys-proxy
opt=/opt/woodys-proxy

command -v go >/dev/null || { echo "Go is needed to build it (the version in go.mod): https://go.dev/dl/" >&2; exit 1; }

# Its own user, with no shell and no groups: it only needs its folder and the network.
if ! id "$user" >/dev/null 2>&1; then
  useradd --system --home-dir "$home" --create-home --shell /usr/sbin/nologin "$user"
fi
install -d -o "$user" -g "$user" -m 700 "$home" "$home/auths"
install -d -o root -g "$user" -m 750 "$etc"
install -d -o root -g root -m 755 "$opt"

# Build from this checkout, as the user who ran sudo (not as root), then install the binary root-owned.
builder="${SUDO_USER:-root}"
out="$(mktemp -d)"
chown "$builder" "$out"
version="$(git -C "$repo" describe --tags --always 2>/dev/null || echo dev)"
sudo -u "$builder" env -C "$repo" CGO_ENABLED=0 go build -trimpath -ldflags "-s -w -X main.Version=$version" -o "$out/cli-proxy-api" ./cmd/server
install -o root -g root -m 755 "$out/cli-proxy-api" "$opt/cli-proxy-api"
rm -rf "$out"

# The config, once: a new random key the runner will send. Root-owned, readable by woody-proxy only.
if [ ! -f "$etc/config.yaml" ]; then
  key="$(head -c 32 /dev/urandom | base64 | tr -d '/+=' | head -c 40)"
  sed "s/@API_KEY@/$key/" "$here/config.yaml.template" > "$etc/config.yaml"
  chown root:"$user" "$etc/config.yaml"
  chmod 640 "$etc/config.yaml"
  echo "New proxy key written to $etc/config.yaml (access.api-keys). Put it in the runner's env file as PROXY_API_KEY."
fi

install -o root -g root -m 644 "$here/woodys-proxy.service" /etc/systemd/system/woodys-proxy.service
systemctl daemon-reload
systemctl enable woodys-proxy >/dev/null
systemctl restart woodys-proxy
echo "woodys-proxy $version is running on 127.0.0.1:8317."
if [ -z "$(ls -A "$home/auths" 2>/dev/null)" ]; then
  echo "Next, sign it in (once each; see woodys/README.md):"
  echo "  sudo -u $user $opt/cli-proxy-api -config $etc/config.yaml -claude-login -no-browser"
  echo "  sudo -u $user $opt/cli-proxy-api -config $etc/config.yaml -codex-device-login"
fi
