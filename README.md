<h1 align="center">MikroTik Manager for Unraid</h1>

<p align="center">Run MikroTik Manager and its databases in one Docker container on Unraid.</p>

<p align="center">
  <a href="https://github.com/2GT-Media-Group-LLC/mikrotik-manager"><img alt="Upstream project" src="https://img.shields.io/badge/Upstream-MikroTik_Manager-orange?style=for-the-badge"></a>
  <a href="https://github.com/users/crywolf203/packages/container/package/mikrotik-manager-unraid"><img alt="GHCR image" src="https://img.shields.io/badge/Image-GHCR-24292f?logo=github&amp;style=for-the-badge"></a>
  <a href="https://github.com/users/crywolf203/packages/container/package/mikrotik-manager-unraid"><img alt="GHCR pulls" src="https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fghcr-badge.elias.eu.org%2Fapi%2Fcrywolf203%2Fmikrotik-manager-unraid%2Fmikrotik-manager-unraid&amp;query=downloadCount&amp;label=GHCR+pulls&amp;style=for-the-badge&amp;logo=github"></a>
  <a href="https://github.com/2GT-Media-Group-LLC/mikrotik-manager/blob/main/LICENSE"><img alt="Upstream license AGPLv3" src="https://img.shields.io/badge/Upstream_license-AGPLv3-blue?style=for-the-badge"></a>
  <a href="https://github.com/crywolf203/mikrotik-manager-unraid/actions/workflows/image.yml"><img alt="Build status" src="https://img.shields.io/github/actions/workflow/status/crywolf203/mikrotik-manager-unraid/image.yml?branch=main&amp;label=Build&amp;style=for-the-badge"></a>
</p>

This unofficial package uses the official [MikroTik Manager](https://github.com/2GT-Media-Group-LLC/mikrotik-manager) builds from 2GT Media Group. It runs on x86-64 with bridge networking. No Docker Compose plugin or privileged access is required.

## Install on Unraid

1. In **Apps**, search for **MikroTik-Manager** by **crywolf203**. If it’s missing, use the manual installation below.
2. Choose **Default** for stable RouterOS management or **beta** for [read-only SwOS monitoring over SNMP](https://github.com/2GT-Media-Group-LLC/mikrotik-manager/blob/dev/docs/gateways.md).
3. Set **Browser origin** to your server’s HTTPS address, such as `https://192.168.1.10:19443`. Replace the IP, match the **WebUI HTTPS** port and omit the trailing slash.
4. Click **Apply**, then open **WebUI**. Verify the self-signed certificate, sign in with `admin` / `admin` and **change the password immediately**.

<details>
<summary>Manual installation with the Unraid template</summary>

Run this once in the Unraid terminal to download the [template](https://github.com/crywolf203/unraid-templates/blob/main/templates/mikrotik-manager.xml).

```bash
file=/boot/config/plugins/dockerMan/templates-user/my-MikroTik-Manager.xml
if [ ! -e "$file" ]; then
  curl -fsSL https://raw.githubusercontent.com/crywolf203/unraid-templates/main/templates/mikrotik-manager.xml -o "$file.tmp" &&
    mv "$file.tmp" "$file"
fi
```

Refresh **Docker → Add Container**, select **MikroTik-Manager** and continue from step 2. For beta, change the repository suffix from `:latest` to `:beta`.

</details>

## Settings and environment variables

**Browser origin** is the only environment variable you need to set for a typical LAN installation. The container generates and stores its database credentials automatically.

| Setting | Example | What it controls |
|---|---|---|
| Image tag | `:latest` | Stable release. Use `:beta` for the upstream preview. Give each installation its own appdata folder. |
| Browser origin (`CORS_ORIGIN`) | `https://192.168.1.10:19443` | The address your browser uses to reach the dashboard. Include the scheme, hostname or IP, and any nonstandard port. Omit paths and trailing slashes. |
| WebUI HTTPS | `19443:443/tcp` | The host port comes first. If you change it, update the port in `CORS_ORIGIN` too. Keep container port `443`. |
| Appdata | `/mnt/user/appdata/mikrotik-manager-aio:/config` | The host folder on the left stores databases, keys, certificates and backups. Keep it writable and back it up before updating. |
| NetFlow (optional) | `12056:2055/udp` | Send flow records to UDP port `12056` on the host. Remove this mapping if unused. |
| Stop timeout | `45s` | Gives the databases time to shut down before Docker forces the container to stop. |
| Restart policy | `unless-stopped` | Restarts the container after a reboot unless you stopped it manually. In Unraid, use **Autostart**. |

## Docker alternatives

Choose **one** installation method. Both examples run the same all-in-one image. Replace `192.168.1.10` with your server’s LAN IP. Outside Unraid, replace the host appdata path with a persistent directory on your Docker host.

<details>
<summary>Docker Compose</summary>

Save as `compose.yaml`.

```yaml
services:
  mikrotik-manager:
    image: ghcr.io/crywolf203/mikrotik-manager-unraid:latest
    container_name: MikroTik-Manager
    restart: unless-stopped
    stop_grace_period: 45s
    environment:
      CORS_ORIGIN: "https://192.168.1.10:19443"
    ports:
      - "19443:443/tcp"
      - "12056:2055/udp" # Optional NetFlow
    volumes:
      - /mnt/user/appdata/mikrotik-manager-aio:/config
```

Run from the directory containing `compose.yaml` to install or update.

```bash
docker compose pull && docker compose up -d
```

</details>

<details>
<summary>Docker CLI</summary>

```bash
docker run -d \
  --name MikroTik-Manager \
  --restart unless-stopped \
  --stop-timeout 45 \
  -e CORS_ORIGIN=https://192.168.1.10:19443 \
  -p 19443:443/tcp \
  -p 12056:2055/udp \
  -v /mnt/user/appdata/mikrotik-manager-aio:/config \
  ghcr.io/crywolf203/mikrotik-manager-unraid:latest
```

</details>

Open the address you set in `CORS_ORIGIN` on your trusted LAN. Verify the self-signed certificate and change the default `admin` / `admin` credentials immediately.

![MikroTik Manager dashboard from 2GT Media Group](https://raw.githubusercontent.com/2GT-Media-Group-LLC/mikrotik-manager/main/.github/images/Dashboard.png)

[Releases](https://github.com/crywolf203/mikrotik-manager-unraid/releases) · [Updates and recovery](MAINTENANCE.md) · [Container support](https://github.com/crywolf203/mikrotik-manager-unraid/issues) · [Upstream issues](https://github.com/2GT-Media-Group-LLC/mikrotik-manager/issues)
