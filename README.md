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

## Settings

| Field | Default |
|---|---|
| Repository | `ghcr.io/crywolf203/mikrotik-manager-unraid:latest` |
| WebUI HTTPS | Host TCP `19443` → container `443` |
| Appdata | `/mnt/user/appdata/mikrotik-manager-aio` → `/config` |
| NetFlow (optional) | Host UDP `12056` → container `2055` |

Use separate appdata folders for stable and beta. Update through Unraid’s **Docker** tab and back up `/config` before upgrading.

![MikroTik Manager dashboard from 2GT Media Group](https://raw.githubusercontent.com/2GT-Media-Group-LLC/mikrotik-manager/main/.github/images/Dashboard.png)

[Releases](https://github.com/crywolf203/mikrotik-manager-unraid/releases) · [Updates and recovery](MAINTENANCE.md) · [Container support](https://github.com/crywolf203/mikrotik-manager-unraid/issues) · [Upstream issues](https://github.com/2GT-Media-Group-LLC/mikrotik-manager/issues)
