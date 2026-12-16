#!/bin/bash
set -euo pipefail
target=previous:local
if [[ $1 == true ]]; then target=candidate:local; fi
mkdir -p scan
docker save "$target" -o scan/image.tar
docker run --rm -v "$PWD/scan:/scan" ghcr.io/aquasecurity/trivy:0.77.0 image \
  --scanners vuln --severity HIGH,CRITICAL --format json --input /scan/image.tar > scan/report.json
rm scan/image.tar
jq -e 'has("Results")' scan/report.json >/dev/null
jq -r '[.Results[]?.Vulnerabilities[]?] | "### Trivy findings\nHigh: \(map(select(.Severity=="HIGH"))|length) • Critical: \(map(select(.Severity=="CRITICAL"))|length)"' scan/report.json >> "$GITHUB_STEP_SUMMARY"
if jq -e 'any(.Results[]?.Vulnerabilities[]?; .Severity=="CRITICAL")' scan/report.json >/dev/null; then
  echo "::warning::Critical findings in $CHANNEL. Review the Trivy report. No independent dependency upgrades are allowed."
fi
jq -r '.Results[]? | .Target as $file | .Vulnerabilities[]? | select(.Severity=="CRITICAL") | [.VulnerabilityID,.PkgName,.InstalledVersion,(.FixedVersion // "no fix reported"),$file] | @tsv' scan/report.json | sort -u | tee scan/critical.tsv
