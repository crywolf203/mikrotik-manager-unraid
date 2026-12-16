# Legacy Compose installation for Unraid

[![Validate upstream](https://github.com/crywolf203/mikrotik-manager-unraid/actions/workflows/validate.yml/badge.svg)](https://github.com/crywolf203/mikrotik-manager-unraid/actions/workflows/validate.yml)

Run [MikroTik Manager](https://github.com/2GT-Media-Group-LLC/mikrotik-manager) on Unraid with persistent cache storage, a WebUI shortcut and optional scheduled updates. This unofficial installer uses the original images from 2GT Media Group. It leaves the application code unchanged.

![Dashboard from the upstream project](https://raw.githubusercontent.com/2GT-Media-Group-LLC/mikrotik-manager/main/.github/images/Dashboard.png)

## Before installing

- Use a fresh installation with Docker running, Docker Compose v2 with `--wait`, and a mounted pool named `cache`. Run `docker compose version` in the Unraid terminal to check. The Compose Manager plugin can provide Compose.
- Keep appdata on that pool and exclude it from transfers to the array. Reserve TCP 18081 and 18443 plus UDP 12055 on your trusted LAN IP. Keep these ports private.
- RouterOS 6 or 7 devices need a reachable RouterOS API. SwOS alone is unsupported. The installer makes no changes to network devices.
- This is a Compose installation. It has not yet been tested on a live Unraid host or listed in Community Applications.

## Install

In the Unraid terminal, download and review the [installer](install.sh). Replace the example address with your server's LAN IPv4 address.

```bash
curl -fsSL https://raw.githubusercontent.com/crywolf203/mikrotik-manager-unraid/main/install.sh -o /tmp/mtm-install.sh
less /tmp/mtm-install.sh
bash /tmp/mtm-install.sh 192.168.1.10
```

After the health checks pass, open **https://192.168.1.10:18443** using your address. Upstream generates a self-signed certificate. Verify the host and change the initial **admin / admin** password immediately under **Settings → Users**. Use the nginx container's WebUI shortcut on later visits.

| Service | Purpose | Host access |
|---|---|---|
| nginx | Dashboard and TLS | TCP 18443 and HTTP redirect on 18081 |
| backend | API, polling and flow collection | UDP 12055 for NetFlow |
| PostgreSQL, Redis, InfluxDB | Configuration, queues and metrics | Internal only |

## Scheduled updates

After a successful install, save the reviewed script and run it whenever you want to update.

```bash
install -m 600 /tmp/mtm-install.sh /mnt/cache/appdata/mikrotik-manager/update.sh
```

In **Settings → User Scripts**, create a script, paste the following and choose a daily or weekly maintenance window. Updates may restart services and apply database migrations. Back up first.

```bash
#!/bin/bash
bash /mnt/cache/appdata/mikrotik-manager/update.sh
```

Each run pulls the stable nginx and backend images and reconciles the stack. It also starts stopped services. Disable the schedule during maintenance. The original Compose file, pinned database images and local installer stay fixed until you review and replace them. GitHub Actions checks the current upstream Compose definition daily on a temporary runner. It never connects to your server.

## Storage and recovery

The root-only directory `/mnt/cache/appdata/mikrotik-manager` holds the generated credentials in `.env`, certificates, encryption material, device backups and database files. Never share this directory or post rendered Compose output. Set the timezone in `.env` if you prefer local time over UTC. If you change the address or HTTPS port, update the bind settings and CORS origin together.

For a consistent backup, pause scheduled updates and run these commands. Copy the entire directory including hidden files to secure storage while stopped, preserving ownership and permissions.

```bash
cd /mnt/cache/appdata/mikrotik-manager
docker compose -p mikrotik-manager -f compose.yaml -f unraid.yaml stop
# Complete the backup before continuing.
docker compose -p mikrotik-manager -f compose.yaml -f unraid.yaml up -d --wait
```

For startup failures, check free ports and run the same Compose command with `ps` or `logs --tail 80 backend` in place of `up -d --wait`. If credentials are missing, restore the matching backup before restarting. Avoid regenerating secrets for existing data.

## Credits

Application, favicon and [screenshots](https://github.com/2GT-Media-Group-LLC/mikrotik-manager#screenshots) by 2GT Media Group. See the [upstream AGPLv3 license](https://github.com/2GT-Media-Group-LLC/mikrotik-manager/blob/main/LICENSE). Report Unraid packaging issues [here](https://github.com/crywolf203/mikrotik-manager-unraid/issues).
