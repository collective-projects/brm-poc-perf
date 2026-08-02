# AGENTS.md — brm-poc-perf

POC-level HTTP server for performance-testing goroutine/thread behavior under
blocking I/O (sleep, file I/O, network I/O, mixed). Leaf/executable project in
the BRM workspace — not a dependency of any other BRM project. ~6 months old,
split out of `brm-server`'s original POC code.

## Workspace layout

One module in a Go workspace (`../go.work`) alongside `brm-config` (hierarchical
YAML+env config library) and `brm-server`. Run `go` commands from within the
workspace so the `replace` in `go.mod` resolves correctly. `brm-config` is an
internal sibling repo — don't modify it without calling it out and getting
confirmation first.

```
brm-poc-perf/
  main.go                     entrypoint: load config, build server, serve, graceful shutdown
  internal/server/             HTTP server + handlers (/status, /rest/blocking)
  pkg/blocking/                Simulator: SLEEP / FILE_IO / NETWORK_IO / MIXED blocking operations
  pkg/models/                  SimpleResponse type
  utils/                       goroutine/thread identification, response helpers
  configs/                     application.yaml (+ -dev/-prod profiles)
  environments/                .env presets for perf-test-client (fast/single-core/multi-core)
  perf-test-client/            Python load-test tool + bash orchestration (pidstat monitoring)
  build/                       build_and_run.sh, start-limited.sh, stop-limited.sh
```

## Architecture

- `main.go` loads config via `brm-config`, builds a `server.Server`, starts it in
  a goroutine, and waits on SIGINT/SIGTERM for graceful shutdown.
- `blocking.Simulator` (`pkg/blocking`) resolves an operation type + min/max
  duration (request params override config defaults) and blocks the calling
  goroutine for a randomized duration via sleep, file reads against generated
  test-data files, non-routable-IP dial timeouts, or a random mix of the three.
- `perf-test-client/` drives load against `/rest/blocking` and correlates it
  with `pidstat` samples of the running server process, orchestrated by
  environment presets in `environments/`.

## Build & test

```
go build ./...                 # from within the workspace (../go.work)
go vet ./...
go run .                       # serves on :8080 by default (see configs/application.yaml)
```

No `_test.go` files exist yet. Modify existing tests rather than adding new
ones once they exist, unless asked otherwise.

## Perf testing

```
./perf-test-client/run-performance-test.sh --env-file environments/fast-test.env
```

Builds/starts the server via `build/start-limited.sh` (CPU/memory constrained,
`taskset` + `GOMAXPROCS`/`GOMEMLIMIT`), runs `load-test.py` against it, and
captures `pidstat` output — all under `logs/`. Linux-only (pidstat/taskset);
`utils.GetCurrentThreadID` only resolves a real thread ID on Linux and returns
0 elsewhere, since that's the only platform this tooling targets.

Config is loaded from `./configs` by default (override with
`APPLICATION_CONFIGURATION_DIR`); env vars override file config (prefix via
`APPLICATION_CONFIGURATION_PREFIX`, profiles via `APPLICATION_PROFILES_ACTIVE`).

## Where to look for open work

`TODOs.md` (feature backlog) and `PLAN.md` (architecture/code review
recommendations, not yet implemented) are the current source of truth for
planned work — check both before starting something new.
