# MikroTik Manager for Unraid

[![Build and smoke test](https://github.com/crywolf203/mikrotik-manager-unraid/actions/workflows/image.yml/badge.svg)](https://github.com/crywolf203/mikrotik-manager-unraid/actions/workflows/image.yml)

One Docker container runs the [MikroTik Manager](https://github.com/2GT-Media-Group-LLC/mikrotik-manager) dashboard, backend, PostgreSQL, Redis and InfluxDB. This repository maintains the Unraid packaging. Both channels use the official application builds and connect the bundled services over loopback. No Docker socket, privileged mode or Compose plugin is needed.

![Upstream dashboard](https://raw.githubusercontent.com/2GT-Media-Group-LLC/mikrotik-manager/main/.github/images/Dashboard.png)

## Install on Unraid

In **Apps**, search for **MikroTik-Manager** from **crywolf203**. If it is not listed yet, run this once in the Unraid terminal to install the template. This command leaves an existing local template untouched.

```bash
file=/boot/config/plugins/dockerMan/templates-user/my-MikroTik-Manager.xml
if [ ! -e "$file" ]; then
  curl -fsSL https://raw.githubusercontent.com/crywolf203/unraid-templates/main/templates/mikrotik-manager.xml -o "$file.tmp" &&
    mv "$file.tmp" "$file"
fi
```

Refresh **Docker → Add Container**, select **MikroTik-Manager** and enter the full browser origin. Keep the WebUI shortcut as `https://[IP]:[PORT:443]/`. Only the host port changes.

Use the [Unraid template](https://github.com/crywolf203/unraid-templates/blob/main/templates/mikrotik-manager.xml) or enter these settings under **Docker → Add Container**. Use bridge networking on an x86-64 server. Choose an unused host port and enter the matching browser origin before clicking **Apply**.

| Setting | Value |
|---|---|
| Repository | `ghcr.io/crywolf203/mikrotik-manager-unraid:latest` |
| HTTPS | Host TCP 19443 → container TCP 443 |
| Browser origin | `CORS_ORIGIN=https://192.168.1.10:19443` (replace the example IP) |
| Storage | `/mnt/user/appdata/mikrotik-manager-aio` → `/config` read/write |
| Optional NetFlow | Host UDP 12056 → container UDP 2055 |

Open the HTTPS address you entered. Expect a self-signed certificate on first launch. Verify the server and change **admin / admin** immediately. Keep the dashboard on a trusted LAN. Use RouterOS API access for devices. For SwOS, see the beta option below.

## Release channels

| Image tag | Use |
|---|---|
| `latest` (default) | Stable upstream build for RouterOS management |
| `beta` | Upstream preview with read-only SwOS monitoring via SNMP |

Select **beta** in Community Applications or change the repository suffix from `:latest` to `:beta` before installation. For a side-by-side test use a different container name, an unused HTTPS port such as 19444, the matching browser origin, and a fresh folder such as `/mnt/user/appdata/mikrotik-manager-beta`. Change or remove the optional UDP mapping as well. Never share a database between running containers or point stable at a database migrated by beta.

In the beta, choose **Inventory → Devices → Add device → SNMP device**, select the switch role and test the connection. See [upstream SNMP documentation](https://github.com/2GT-Media-Group-LLC/mikrotik-manager/blob/dev/docs/gateways.md) and [the maintainer's SwOS update](https://github.com/2GT-Media-Group-LLC/mikrotik-manager/issues/607#issuecomment-7739787166). SwOS configuration remains in the switch's own web interface.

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

GitHub Actions checks both channels daily. Images rebuild only when an upstream input or runtime packaging changes. Each channel uses the official frontend and backend from one revision and the exact database image digests in that revision's Compose file. See the [release and recovery guide](MAINTENANCE.md) for verification, Trivy, Renovate and restore instructions.

**Existing users:** New installations use upstream PostgreSQL 15. Older PostgreSQL 17 clusters stay on a pinned compatibility runtime. Never downgrade a data directory in place. When a new runtime first starts with existing data it makes an offline snapshot under `/config/recovery`. Allow room for up to four full archives during rotation.  Use Unraid's container update controls or schedule your preferred updater. Updates can run migrations. Stop the container and back up **all** of `/config` including secrets, certificates and databases before upgrading. Keep that folder on a single pool. For recovery restore the complete backup with its matching image.

## Earlier Compose installs

This image requires a **fresh directory**. The original Compose stack uses PostgreSQL 15 and a different data layout. Never mount its data directly into this image. To pause the old stack, disable any scheduled Compose updater, then run

```bash
cd /mnt/cache/appdata/mikrotik-manager && docker compose -p mikrotik-manager -f compose.yaml -f unraid.yaml stop
```

This leaves the old containers, volumes and credentials in place. No migration is automatic. For existing deployments see the [original Compose instructions](COMPOSE.md).

For startup failures check `docker logs --tail 100 MikroTik-Manager` and check for host port conflicts. Redact credentials before sharing logs.

## Credits

Application, favicon and [screenshots](https://github.com/2GT-Media-Group-LLC/mikrotik-manager#screenshots) by 2GT Media Group. See the [upstream AGPLv3 license](https://github.com/2GT-Media-Group-LLC/mikrotik-manager/blob/main/LICENSE). Report [Unraid packaging issues here](https://github.com/crywolf203/mikrotik-manager-unraid/issues). Request [application features upstream](https://github.com/2GT-Media-Group-LLC/mikrotik-manager/issues).
