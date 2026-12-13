---
name: delivery
description: Ships Swift server packages. Use when verifying a change with CI's build, tests and checks, setting up a backend's or a library's CI/CD, a release, a container image, a deployment to Dokploy or another platform, preparing for the first production deploy, or fixing a CI failure. Builds on GitHub Actions workflows from swift-microservices/ci. Not for iOS or macOS app distribution. Applies even when the user only says CI, deploy, ship or Dockerfile.
---

# Delivery

One image per commit on `main`, checked before it merges, deployed to staging, then promoted to production by hand.

## Instructions

- Copy the task's [checklist](#checklists) into the response, tick each item as it's done, and end with it. Every task that changes code ends with Verify.
- Read [`swift-microservices/ci`'s README](https://github.com/swift-microservices/ci#readme) before setting up CI: it gives each workflow's file, inputs and secrets.
- After the conversation is compacted, load this skill again.

## The gate

Every change passes these, locally through Verify and again in CI:

| Check | Holds a change to |
|---|---|
| `-warnings-as-errors` | No compiler warnings |
| `--explicit-target-dependency-import-check error` | Importing only what `Package.swift` gives the target |
| `--disable-automatic-resolution`, for the backend | The committed `Package.resolved` |
| `-require-explicit-sendable`, for a library | Every public type stating whether it's `Sendable` |
| swift-format's strict lint, and license headers | The repository's `.swift-format` and `.license_header_template` |
| The OpenAPI document against the base branch's | No break for a released client |
| The tests, on Linux with Postgres | Every suite, with none skipped |

## CI

A backend's `ci.yml` calls `service.yml`, and a library's `library.yml`. Every `uses:` is pinned to a release's full commit, with the release in a comment.

```yaml
jobs:
  ci:
    name: CI
    permissions:
      contents: read
      packages: write
    uses: swift-microservices/ci/.github/workflows/service.yml@<commit>  # <release>
    with:
      linux_host_archs: '["aarch64"]'
      postgres_image: postgres:18-alpine
      linux_env_vars: '{"POSTGRES_TEST_HOST": "postgres", "POSTGRES_TEST_PASSWORD": "postgres"}'
      openapi_breakage_check_path: Sources/Gateway/openapi.yaml
      foundation_linking_check_enabled: false
```

- `linux_host_archs` is what the platform's servers run; the tests and the image use the same.
- The executable links Foundation through its dependencies, so the backend turns that check off.
- A library's pull request carries one semver label, and its release tags the next version.
- Another CI host runs `scripts/swift_ci.sh` and the same checks.

## The image

`Containerfile` builds the one product with a static standard library on the `swift:<version>` of the package's tools version, and copies it to a slim image of the same distribution. It runs as an unprivileged user, with the executable as its entrypoint, so a command is its argument: `serve`.

## The deployment

What every platform's deploy does:

- It publishes a commit's image once and deploys it by digest.
- It runs `migrate` to completion first. `worker run` and then `serve` start on the new image only once `migrate` exits 0; a failure leaves both on the previous one.
- `serve` takes traffic once `GET /health` answers. The worker's stop timeout is longer than its shutdown period (the **temporal** skill's worker).
- Deploys to one environment run one at a time.
- A rollback deploys an earlier image on the current schema, which each migration keeps usable (the **persistence** skill's migrations).
- Before the first deploy, the environment has its database and roles, its Temporal namespace, and its secrets and key files.

## Examples

- `bookshelf-server`'s image is `ghcr.io/bookshelf/bookshelf-server:<commit>`.
- Its three applications run `migrate`, `worker run` and `serve`.

## Checklists

### Verify

```
- [ ] scripts/swift_ci.sh build, then test, with POSTGRES_TEST_PASSWORD set when a Postgres target changed (--library for a library)
- [ ] The code-style skill's scripts/check_style.sh, and swift-format's strict lint
- [ ] The architecture skill's scripts/check_boundaries.sh <Project>
- [ ] Fix each failure at its cause and repeat until all pass; leave unticked what couldn't run here, and say why
```

### Set up CI/CD

```
- [ ] ci.yml, pinned to the CI repository's latest release (CI)
- [ ] .swift-format, .license_header_template and .licenseignore
- [ ] The Containerfile and .dockerignore (The image)
- [ ] The staging job, and deploy.yml for production (The deployment; dokploy.md on Dokploy)
- [ ] Verify
```

### Prepare for production

```
- [ ] The plan's Operations, each answered by the user
- [ ] The database's roles, its TLS mode, its backups restored once, and every pool within max_connections
- [ ] Each process's secrets and key files, and nothing more (the security skill)
- [ ] Logs, metrics and traces arriving from staging (the observability skill)
- [ ] A rollback tried on staging
- [ ] Verify
```

## Available Scripts

Run from the package's root; it exits non-zero on failure:

| Script | Purpose | Arguments |
|---|---|---|
| `scripts/swift_ci.sh` | `swift build` or `swift test` with the flags CI applies | `[--library] <build\|test> [arguments…]` |

## Gotchas

- Postgres suites are skipped without `POSTGRES_TEST_PASSWORD`, so a green local run may have proved nothing about a statement.
- A stop timeout shorter than the worker's shutdown period cuts activities off, and they run their effects again.

## References

| Reference | Read when |
|---|---|
| [dokploy.md](references/dokploy.md) | Deploying to Dokploy; another platform follows The deployment alone |
