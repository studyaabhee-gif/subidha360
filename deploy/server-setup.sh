#!/bin/bash
# Runs on the server, called by deploy.ps1. Safe to run again on every update.
set -euo pipefail
up=/root/subidha360-upload
app=/opt/subidha360

# First time only: Docker, a firewall and some swap for building.
if ! command -v docker >/dev/null; then
  curl -fsSL https://get.docker.com | sh
fi
if command -v ufw >/dev/null && ! ufw status | grep -q 'Status: active'; then
  ufw allow OpenSSH
  ufw allow 80/tcp
  ufw allow 443/tcp
  ufw allow 443/udp
  ufw --force enable
fi
if [ ! -f /swapfile ]; then
  fallocate -l 2G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile >/dev/null
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

# Keep the login secret across updates, so nobody is logged out.
secret=""
if [ -f "$app/deploy/.env" ]; then
  secret=$(grep '^JWT_SECRET=' "$app/deploy/.env" | cut -d= -f2- || true)
fi
if [ -z "$secret" ]; then
  secret=$(openssl rand -base64 48 | tr -d '\n')
fi

# Replace the code; secrets/ is kept.
mkdir -p "$app"
find "$app" -mindepth 1 -maxdepth 1 ! -name secrets -exec rm -rf {} +
tar -xf "$up/src.tar" -C "$app"
mkdir -p "$app/mobile/build"
tar -xzf "$up/web.tgz" -C "$app/mobile/build"
install -m 600 "$up/env" "$app/deploy/.env"
echo "JWT_SECRET=$secret" >> "$app/deploy/.env"
mkdir -p "$app/secrets"
if [ -f "$up/firebase-key.json" ]; then
  # The API runs as the distroless "nonroot" user, 65532.
  install -m 600 -o 65532 -g 65532 "$up/firebase-key.json" "$app/secrets/firebase-key.json"
fi
rm -rf "$up"

cd "$app/deploy"
docker compose up -d --build --remove-orphans
docker image prune -f >/dev/null
