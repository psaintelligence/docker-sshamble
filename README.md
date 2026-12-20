# Docker SSHamble

[![Container Build & Publish](https://github.com/psaintelligence/docker-sshamble/actions/workflows/docker-publish.yml/badge.svg)](https://github.com/psaintelligence/docker-sshamble/actions/workflows/docker-publish.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](https://github.com/psaintelligence/docker-sshamble/blob/main/LICENSE)

Maintained by **[PSA Intelligence](https://github.com/psaintelligence)**.

Non-root Docker packaging of [**SSHamble**](https://sshamble.com) (`runZeroInc/sshamble`) by [HD Moore](https://github.com/hdm) — a security scanner for unexpected exposures in SSH implementations — with a pre-fetched [badkeys](https://badkeys.info/) cache baked into the image.

## Features

- Multi-stage Go 1.27 build into a minimal, digest-pinned `debian:trixie-slim` runtime image.
- Runs as a dedicated non-root user (`uid 10001`, `sshamble`) with read-only access to the pre-fetched `/badkeys` cache (also compatible with `-u "$(id -u):$(id -g)"` via `/.cache/badkeys`).
- Includes `badkeys-update` data baked at build time so scans work offline without extra setup.

## Quick Start

**GitHub Container Registry (Primary):** `ghcr.io/psaintelligence/sshamble:latest`
**Docker Hub (Secondary Mirror):** `psaintelligence/sshamble:latest`

| Registry | Package Page | Pull Command |
| --- | --- | --- |
| **GitHub Container Registry (Primary)** | https://github.com/psaintelligence/docker-sshamble/pkgs/container/sshamble | `docker pull ghcr.io/psaintelligence/sshamble:latest` |
| **Docker Hub (Secondary)** | https://hub.docker.com/r/psaintelligence/sshamble | `docker pull psaintelligence/sshamble:latest` |

```bash
docker run --rm -it ghcr.io/psaintelligence/sshamble:latest scan -o - 10.0.0.0/24
```

### Docker Compose

See [`examples/docker-compose.yml`](examples/docker-compose.yml):

```bash
docker compose -f examples/docker-compose.yml run --rm sshamble
```

### Extended Wrapper Script (`examples/sshamble.sh`)

To write scan results and analysis directories directly into your current working directory with your host UID/GID (credit to [`@jcormier`](https://github.com/jcormier)):

```bash
./examples/sshamble.sh scan -o scan-results.json 10.0.0.0/24
./examples/sshamble.sh analyze -o results-directory scan-results.json
```

## Configuration

All CLI arguments after the image name are forwarded directly to `/usr/local/bin/sshamble`. Run `--help` for available subcommands and flags:

```bash
docker run --rm ghcr.io/psaintelligence/sshamble:latest -h
```

## Security & Verification

All `v*` release images are scanned with Trivy, signed with keyless Sigstore Cosign (GitHub Actions OIDC), and published with GitHub Artifact Attestations (SLSA provenance and CycloneDX SBOM) on GHCR.

```bash
# Verify GitHub SLSA build provenance (GHCR)
gh attestation verify oci://ghcr.io/psaintelligence/sshamble:latest \
  --owner psaintelligence

# Verify GitHub CycloneDX SBOM attestation (GHCR)
gh attestation verify oci://ghcr.io/psaintelligence/sshamble:latest \
  --owner psaintelligence \
  --predicate-type https://cyclonedx.org/bom

# Verify Sigstore Cosign keyless signature (GHCR or Docker Hub)
cosign verify ghcr.io/psaintelligence/sshamble:latest \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity-regexp '^https://github\.com/psaintelligence/github-workflows-public/\.github/workflows/container-publish\.yml@'
```

## Building from Source & Local Testing

| Build `ARG` | Default | Description |
| --- | --- | --- |
| `COMMIT_TAG` | `v0.5.2` | Upstream `runZeroInc/sshamble` ref (`<branch-or-tag>` or `<branch>+<commit>`) |
| `SOURCE_REPO` | `https://github.com/runZeroInc/sshamble.git` | Upstream Git repository URL |
| `COMMIT_REF` | `unknown` | OCI `org.opencontainers.image.version` label |
| `COMMIT_HASH` | `unknown` | OCI `org.opencontainers.image.revision` label |
| `BUILD_DATE` | `unknown` | OCI `org.opencontainers.image.created` label |

```bash
make build  # Build local image with Git/date OCI labels
make lint   # Run Hadolint, ShellCheck, compose, and README checks
make test   # Run container smoke tests (./tests/run.sh)
make scan   # Run Trivy vulnerability scan (HIGH,CRITICAL)
make check  # Run lint, test, and scan
```

Or run directly:

```bash
docker build -t ghcr.io/psaintelligence/sshamble:local .

# Run container smoke tests
./tests/run.sh
```

## Credits & License

- **Upstream project** — [`runZeroInc/sshamble`](https://github.com/runZeroInc/sshamble) by [HD Moore](https://github.com/hdm)
- **Badkeys** — [badkeys.info](https://badkeys.info/)
- **License** — Apache License 2.0 — see [LICENSE](LICENSE).
