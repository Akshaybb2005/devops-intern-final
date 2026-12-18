[![CI](https://github.com/YOUR_GITHUB_USER/devops-intern-final/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/YOUR_GITHUB_USER/devops-intern-final/actions/workflows/ci.yml)

# devops-intern-final

**Author:** YOUR NAME  **Submission date:** 2026-12-18  **Assigned by:** Friendy

An end-to-end pipeline for a containerised NGINX site:
Git → GitHub Actions CI → GHCR → HashiCorp Nomad (+ Consul) → Grafana Loki.

> **Evidence convention.** Blocks marked `📋 PASTE` must contain the *real* output from your own run before submission.
> Nothing in this README claims an output that has not been observed.

## Architecture

```
 developer ── git push / PR ──▶ GitHub (main)
                                   │
                                   ▼
                       GitHub Actions: ci.yml
          lint ─▶ build ─▶ test (healthcheck.sh) ─▶ publish
                                   │ (push to main only, GITHUB_TOKEN)
                                   ▼
                  ghcr.io/<user>/devops-intern-final:<sha>|latest
                                   │ docker driver pulls <sha>
                                   ▼
        Nomad job nginx-app  ──registers──▶  Consul service + /healthz check
        (rolling update, auto_revert)
                                   │ container stdout/stderr
                                   ▼
          Promtail (docker_sd, labels job/container/nomad_alloc_id/service)
                                   ▼
                        Loki ◀── queried by ── Grafana Explore
```

Each stage consumes the previous one's output: CI builds the `app/` image tagged with the commit SHA; the same image tarball is tested then pushed; Nomad deploys that SHA tag; Promtail ships the running container's logs.

## Prerequisites (pinned)

| Tool | Version used |
|------|--------------|
| Docker Engine | 27.x |
| Docker Compose | ≥ 2.23.1 (inline `configs.content`) |
| Nomad | 1.9.x |
| Consul | 1.20.x |
| ShellCheck | 0.10.0 |
| curl, git | any recent |

Update the table to the versions you actually ran (`docker version`, `nomad version`, `consul version`, `shellcheck --version`).

## Quick Start (clone → running app, 7 commands)

```sh
git clone https://github.com/YOUR_GITHUB_USER/devops-intern-final.git
cd devops-intern-final
docker build --build-arg BUILD_SHA="$(git rev-parse HEAD)" -t devops-intern-final:local app
docker run -d --name nginx-app -p 8080:8080 devops-intern-final:local
./scripts/healthcheck.sh http://localhost:8080/healthz
curl -s localhost:8080/ | grep -i build
docker rm -f nginx-app
```

## Task 1 — Source control

Conventional commits (`feat:`, `fix:`, `docs:`, `ci:`, `chore:`), work on `feature/*`, merged to `main` through a PR, final state tagged `v1.0.0`.

```sh
git switch -c feature/pipeline
# ...incremental commits...
git push -u origin feature/pipeline
gh pr create --base main --title "feat: end-to-end NGINX pipeline" --body "What changed, how it was tested, risks."
# self-review, then:
gh pr merge --merge
git switch main && git pull
git tag -a v1.0.0 -m "Final submission" && git push origin v1.0.0
```

📋 PASTE `git log --oneline --graph --decorate` and the PR link here.

## Task 2 — Scripts

* `scripts/sysinfo.sh` – user/EUID, hostname, kernel, ISO-8601 date, `df -h`, memory, Docker daemon status.
* `scripts/healthcheck.sh [URL]` – defaults to `http://localhost:8080`; exit `0` only on HTTP 200, `1` when unhealthy, `2` on missing dependency. `RETRIES`/`DELAY` env vars enable wait-for-ready loops (used by CI).
* The assessment requires both `set -euo pipefail` and "POSIX". `pipefail` is not POSIX, so the shebang is `#!/bin/bash` while the constructs used stay POSIX-style.

```sh
git update-index --chmod=+x scripts/sysinfo.sh scripts/healthcheck.sh
git ls-files -s scripts/      # mode must be 100755
shellcheck scripts/*.sh
```

📋 PASTE sample output of `./scripts/sysinfo.sh`, `./scripts/healthcheck.sh` (success) and a failing run (`echo $?`).

## Task 3 — Container

Design choices:

* `nginxinc/nginx-unprivileged:1.27-alpine` – pinned tag, runs as uid 101, no `latest`.
* `app/nginx.conf` – port 8080, `/healthz` → `200 ok`, all temp/pid paths in `/tmp`, logs to stdout/stderr, `X-Build-SHA` response header.
* `ARG BUILD_SHA` is substituted into `index.html` and the header at build time.
* `EXPOSE 8080` and a `HEALTHCHECK` using `wget` against `/healthz`.

```sh
docker build --build-arg BUILD_SHA="$(git rev-parse HEAD)" -t devops-intern-final:local app
docker run -d --name nginx-app -p 8080:8080 devops-intern-final:local
docker images devops-intern-final          # must be < 60 MB
curl -i localhost:8080/
curl -i localhost:8080/healthz
docker exec nginx-app id                   # uid=101(nginx)
```

📋 PASTE `docker images` (size), both `curl -i` outputs, and `docker inspect --format '{{.State.Health.Status}}' nginx-app`.

## Task 4 — CI (`.github/workflows/ci.yml`)

| Job | What it does |
|-----|--------------|
| `lint` | `shellcheck scripts/*.sh`, `hadolint` on `app/Dockerfile` |
| `build` | builds with `BUILD_SHA=${{ github.sha }}`, saves the image as an artifact |
| `test` | loads that image, starts it, waits for readiness, runs `healthcheck.sh`; non-200 fails the job (and blocks `publish`) |
| `publish` | push to `main` only; pushes the *tested* image to `ghcr.io/<owner>/devops-intern-final` as `:<sha>` and `:latest` |

Security: workflow default is `contents: read`; only `publish` gets `packages: write`; authentication uses the ephemeral `GITHUB_TOKEN`; actions are pinned to major versions.
After the first publish, make the GHCR package **public** (Package settings → Change visibility) so Nomad can pull without credentials.

📋 PASTE a screenshot of the green run → `docs/screenshots/ci-green.png`, and reference it inline:
`![CI green](docs/screenshots/ci-green.png)`

## Task 5 — Nomad

Edit `image_repo` default in `nomad/nginx-app.nomad.hcl` to your GHCR path. Resources are the specified 100 MHz / 64 MB (no deviation). `image_tag` has no default so `latest` can never be deployed implicitly.

```sh
consul agent -dev &                      # terminal 1
sudo nomad agent -dev -bind 0.0.0.0 \
  -network-interface='{{ GetDefaultInterfaces | attr "name" }}' &   # terminal 2 (Linux, needs Docker)
export NOMAD_ADDR=http://127.0.0.1:4646
SHA=<commit sha published by CI>
nomad job validate -var="image_tag=$SHA" nomad/nginx-app.nomad.hcl
nomad job plan     -var="image_tag=$SHA" nomad/nginx-app.nomad.hcl
nomad job run      -var="image_tag=$SHA" nomad/nginx-app.nomad.hcl
nomad job status nginx-app
```

Rolling update demo / auto-revert: deploy a second SHA, then deploy a bad tag (e.g. `-var=image_tag=does-not-exist`) and observe `nomad job status` / `nomad job history` revert to the last good version.

📋 PASTE `validate`, `plan`, `run`, `status` (allocation `running`, `healthy`), and the Consul UI check (`http://localhost:8500`).

## Task 6 — Loki

```sh
docker compose -f monitoring/docker-compose.yaml up -d
```

Full record (labels, LogQL queries, results, problems) lives in [`monitoring/loki_setup.md`](monitoring/loki_setup.md). Grafana: <http://localhost:3000> → Explore → Loki.
Screenshot: `![Explore](docs/screenshots/grafana-explore.png)` (📋 you must capture this).

## Troubleshooting

> Replace/extend this with failures **you** hit. Common candidates on this stack are listed as prompts; keep only those that really happened, with your actual fix.

1. **Container exits with `bind() to 0.0.0.0:80 failed (13: Permission denied)`** – happens when using stock `nginx` as non-root. Fix: unprivileged base image + port 8080 + `/tmp` pid/temp paths.
2. **`nomad ... Failed to pull image ... denied`** – GHCR package is private by default. Fix: make it public or add registry auth to the Nomad client.
3. **ShellCheck SC3040 on `set -o pipefail` with `#!/bin/sh`** – `pipefail` isn't POSIX; use a bash shebang.
4. **Promtail shows no streams** – socket not mounted/readable, or containers started before Promtail (positions). Check `docker logs` of promtail and `http://localhost:9080/targets`.
5. **GHCR push `denied: installation not allowed to Create organization package`/repo name uppercase** – image path must be lower-case; the workflow lower-cases `GITHUB_REPOSITORY`.

## Known Limitations

* Single Nomad/Consul dev agent: no ACLs, TLS or HA; not production-ready.
* Promtail is in maintenance mode upstream; Grafana Alloy is the successor.
* `status` is a Loki label (low cardinality here); at scale prefer query-time parsing.
* Grafana runs with anonymous Admin access for convenience; Loki has no auth and local filesystem storage.
* Base image is not rebuilt automatically for CVEs (would add Dependabot/Trivy scan).
* No image signing (cosign) or SBOM.
