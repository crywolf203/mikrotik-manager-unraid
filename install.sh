#!/bin/bash
# Unraid User Scripts: run once manually, then schedule daily.
# First run requires the server LAN IPv4 address as argument or MTM_IP.
set -euo pipefail
umask 077
root=/mnt/cache/appdata/mikrotik-manager
mountpoint -q /mnt/cache || { echo "Cache pool unavailable"; exit 1; }
docker compose version
docker info >/dev/null
mkdir -p "$root"
[[ ! -L "$root" && -O "$root" ]] || { echo "Use a root-owned appdata directory"; exit 1; }
chmod 700 "$root"
cd "$root"
exec 9>.update.lock
flock -n 9 || exit 1
if [[ ! -s .env ]]; then
  [[ ! -e postgres_data && ! -e compose.yaml ]] || { echo "Restore missing .env from backup"; exit 1; }
  ipaddr=${MTM_IP:-${1:-}}
  [[ $ipaddr =~ ^[0-9]+(\.[0-9]+){3}$ ]] && ip -4 -o addr show | grep -F " $ipaddr/" >/dev/null || { echo "Provide this server's LAN IPv4 address"; exit 1; }
  {
    echo "BIND_ADDRESS=$ipaddr"
    echo "NETFLOW_BIND_ADDRESS=$ipaddr"
    echo "CORS_ORIGIN=https://$ipaddr:18443"
    echo "HTTP_PORT=18081"
    echo "HTTPS_PORT=18443"
    echo "NETFLOW_PORT=12055"
    echo "TZ=UTC"
    echo "MTM_TAG=latest"
    for key in DB_PASSWORD REDIS_PASSWORD INFLUXDB_ADMIN_PASSWORD INFLUXDB_TOKEN; do
      value=$(openssl rand -hex 32)
      echo "$key=$value"
    done
  } > .env.new
  mv .env.new .env
fi
cat > unraid.yaml <<'EOF'
services:
  nginx:
    labels:
      net.unraid.docker.icon: "https://raw.githubusercontent.com/2GT-Media-Group-LLC/mikrotik-manager/main/frontend/public/favicon.svg"
      net.unraid.docker.webui: "https://[IP]:[PORT:443]/"
volumes:
  postgres_data:
    driver: local
    driver_opts:
      type: none
      o: bind
      device: /mnt/cache/appdata/mikrotik-manager/postgres_data
  redis_data:
    driver: local
    driver_opts:
      type: none
      o: bind
      device: /mnt/cache/appdata/mikrotik-manager/redis_data
  influxdb_data:
    driver: local
    driver_opts:
      type: none
      o: bind
      device: /mnt/cache/appdata/mikrotik-manager/influxdb_data
  backups_data:
    driver: local
    driver_opts:
      type: none
      o: bind
      device: /mnt/cache/appdata/mikrotik-manager/backups_data
  certs_data:
    driver: local
    driver_opts:
      type: none
      o: bind
      device: /mnt/cache/appdata/mikrotik-manager/certs_data
  app_data:
    driver: local
    driver_opts:
      type: none
      o: bind
      device: /mnt/cache/appdata/mikrotik-manager/app_data
EOF
mkdir -p {postgres,redis,influxdb,backups,certs,app}_data
if [[ ! -s compose.yaml ]]; then
  curl -fsSL --retry 3 https://raw.githubusercontent.com/2GT-Media-Group-LLC/mikrotik-manager/main/docker-compose.ghcr.yml -o compose.new
  docker compose -p mikrotik-manager -f compose.new -f unraid.yaml config -q
  mv compose.new compose.yaml
fi
stack() { docker compose -p mikrotik-manager -f compose.yaml -f unraid.yaml "$@"; }
stack config -q
if [[ ${MTM_VALIDATE_ONLY:-0} == 1 ]]; then
  stack config --format json | jq -e '
    (.services | keys == ["backend","influxdb","nginx","postgres","redis"]) and
    (.services.nginx.image | endswith("-nginx:latest")) and
    (.services.backend.image | endswith("-backend:latest")) and
    ([.services[].ports[]?.published] | sort == ["12055","18081","18443"]) and
    ([.volumes[].driver_opts.type] == ["none","none","none","none","none","none"])'
  exit
fi
stack pull
stack up -d --wait --wait-timeout 300
stack ps
grep '^CORS_ORIGIN=' .env
echo 'First login: change admin/admin immediately in Settings > Users.'
