# MikroTik Manager for Unraid

[![Build and smoke test](https://github.com/crywolf203/mikrotik-manager-unraid/actions/workflows/image.yml/badge.svg)](https://github.com/crywolf203/mikrotik-manager-unraid/actions/workflows/image.yml)

One Docker container runs the [MikroTik Manager](https://github.com/2GT-Media-Group-LLC/mikrotik-manager) dashboard, backend, PostgreSQL 17, Redis and InfluxDB. The image uses the official stable application builds. The packaging changes how these processes run and connects them over loopback. No Docker socket, privileged mode or Compose plugin is needed.

![Upstream dashboard](https://raw.githubusercontent.com/2GT-Media-Group-LLC/mikrotik-manager/main/.github/images/Dashboard.png)

## Install on Unraid

Use the [Unraid template](https://github.com/crywolf203/unraid-templates/blob/main/templates/mikrotik-manager.xml) or enter these settings under **Docker → Add Container**. Use bridge networking on an x86-64 server. Choose an unused host port and enter the matching browser origin before clicking **Apply**.

| Setting | Value |
|---|---|
| Repository | `ghcr.io/crywolf203/mikrotik-manager-unraid:latest` |
| HTTPS | Host TCP 19443 → container TCP 443 |
| Browser origin | `CORS_ORIGIN=https://192.168.1.10:19443` (replace the example IP) |
| Storage | `/mnt/user/appdata/mikrotik-manager-aio` → `/config` read/write |
| Optional NetFlow | Host UDP 12056 → container UDP 2055 |

Open the HTTPS address you entered. Expect a self-signed certificate on first launch. Verify the server and change **admin / admin** immediately. Keep the dashboard on a trusted LAN. Use RouterOS API access for devices. SwOS alone is unsupported.

## Docker CLI

Replace the IP with your server address. If changing 19443, update both occurrences.

```bash
docker run -d --name MikroTik-Manager --restart unless-stopped --stop-timeout 45 \
  -p 19443:443 -p 12056:2055/udp \
  -e CORS_ORIGIN=https://192.168.1.10:19443 \
  -v /mnt/user/appdata/mikrotik-manager-aio:/config \
  ghcr.io/crywolf203/mikrotik-manager-unraid:latest
```

## Updates and backups

GitHub Actions rebuilds daily from stable upstream images. It checks the dashboard and API on first boot and restart before pushing `latest` and a numbered build tag. Use Unraid's container update controls or schedule your preferred updater. Updates can run migrations. Stop the container and back up **all** of `/config` including secrets, certificates and databases before upgrading. Keep that folder on a single pool. For recovery restore the complete backup with its matching image.

## Earlier Compose installs

This image requires a **fresh directory**. The original Compose stack uses PostgreSQL 15 and a different data layout. Never mount its data directly into this image. To pause the old stack, disable any scheduled Compose updater, then run

```bash
cd /mnt/cache/appdata/mikrotik-manager && docker compose -p mikrotik-manager -f compose.yaml -f unraid.yaml stop
```

This leaves the old containers, volumes and credentials in place. No migration is automatic. For existing deployments see the [original Compose instructions](COMPOSE.md).

For startup failures check `docker logs --tail 100 MikroTik-Manager` and check for host port conflicts. Redact credentials before sharing logs.

## Credits

Application, favicon and [screenshots](https://github.com/2GT-Media-Group-LLC/mikrotik-manager#screenshots) by 2GT Media Group. See the [upstream AGPLv3 license](https://github.com/2GT-Media-Group-LLC/mikrotik-manager/blob/main/LICENSE). Report Unraid packaging issues [here](https://github.com/crywolf203/mikrotik-manager-unraid/issues).
