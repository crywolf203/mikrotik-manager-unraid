# Release and recovery guide

## What triggers an update

The daily workflow checks stable and beta separately. It resolves the two application images to digests and requires matching OCI version and revision labels. It reads the upstream Compose file from that exact commit. Each database must be pinned by SHA-256. A missing pin, an unexpected database series, mismatched application images or a changed service set stops that channel. Review new data formats and add a migration test before changing the allowlist.

The lock covers the two upstream images, three database images and a hash of the runtime packaging files. Documentation and monitoring-tool changes alone do not cause a rebuild. The generated lock is attached to each GitHub Release and stored in the image at `/etc/mtm-upstream.lock`. Use the versioned release tag to reproduce a deployment. The regular tags remain `latest` and `beta`.

The image takes nginx and Certbot from the upstream web image and Node and the compiled app from the upstream backend. The databases come from the three upstream images. One shared Linux filesystem means this is not five independent upstream environments. Bash, curl, tini and the legacy PostgreSQL runtime are copied from a fixed pre-conversion Unraid image. No package manager upgrades the runtime during assembly.

## Existing installations

New folders initialize PostgreSQL 15. A previous Unraid installation with a PostgreSQL 17 cluster keeps the frozen 17 runtime. Automatic downgrades are unsafe. This compatibility runtime will not receive independent patches. Plan a reviewed data migration before retiring it. Do not edit PG_VERSION or point the image at a Compose data directory.

## Backups

On an image change with an existing database, startup saves an offline compressed snapshot of /config, including credentials and metrics, before launching services. The three most recent automatic snapshots are kept in /config/recovery. Keep sufficient space for the next complete archive. A backup failure prevents startup. Large installations can take longer than the Docker health check window.

These archives contain sensitive keys. Keep appdata private and maintain separate encrypted off-server backups. To roll back, stop the container, retain the failed folder, and extract the selected pre-upgrade archive as root into a **new empty folder** preserving ownership. Set the container to its previous image tag and mount the recovered folder at /config. Verify the dashboard and device inventory before resuming updates.

## Reviews

Renovate runs weekly in local lookup mode for automation tools only. It cannot merge runtime upgrades. Trivy checks high and critical findings, including on days with no new image. Review the JSON report in the Actions artifacts. Findings are advisory to avoid overriding upstream pins. A scanner execution failure blocks publication. The recovery check also restores the archive in a separate volume and checks a saved SQL record under the previous image. The checks use disposable volumes, never a live Unraid server.
