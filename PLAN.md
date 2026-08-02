# PLAN.md — Architecture & Code Review Recommendations

Findings from a full-codebase review (2026-07-31). Nothing here has been
implemented — this is a prioritized backlog to work through deliberately,
separate from `TODOs.md` (feature backlog). Each item names the file(s), the
problem, and a suggested direction; sizing/approach should be finalized before
starting.

## High — undermines the tool's own purpose

1. **`runtime.NumCPU()` is logged and labeled as `"maxOSThreads"`, but Go
   doesn't cap OS threads at NumCPU.** `main.go` line 40:
   `logger.Info("Runtime information", "maxOSThreads", runtime.NumCPU())`.
   `NumCPU()` reports logical processor count (effectively the `GOMAXPROCS`
   ceiling for scheduling goroutines onto Ps), not a limit on OS threads — the
   Go runtime spins up additional OS threads (default limit ~10,000, via
   `debug.SetMaxThreads`) whenever goroutines block in syscalls, which is
   exactly what `blocking.Simulator`'s Sleep/FileIO/NetworkIO operations do.
   For a project whose entire purpose is observing goroutine/thread behavior
   under blocking I/O, mislabeling this metric hides the effect being tested.
   Fix direction: log `runtime.GOMAXPROCS(0)` as what it is, and if a live OS
   thread count is wanted, read it from `/proc/self/status` (Linux-only, like
   the rest of this tooling) or drop the claim entirely.

## Medium — reliability & maintainability

2. **Test data files are (re)created unconditionally on every startup**,
   regardless of configured `operation-type`. `pkg/blocking/simulator.go`
   `New` always calls `ensureTestDataFiles()`, which writes up to ~11MB across
   4 files to disk even when `operation-type` is `SLEEP` or `NETWORK_IO` and
   `FILE_IO`/`MIXED` will never be exercised. Fix direction: only create test
   data lazily, the first time `performFileIoBlocking` actually runs (or at
   least skip `ensureTestDataFiles` when the configured/possible operation
   types don't include `FILE_IO`/`MIXED`).

3. **`testDataDir` is hardcoded to `"testdata/blocking"`** (relative path,
   `pkg/blocking/simulator.go` `New`), unlike every other tunable in this
   simulator (operation type, min/max block period), which comes from config.
   Breaks if the process's working directory isn't the repo root (e.g. run
   via a systemd unit or from `build/`). Fix direction: make it a config key
   under `blocking` (e.g. `blocking.test-data-dir`), defaulting to the current
   value.

4. **File I/O blocking duration is a hand-tuned heuristic, not an actual
   guarantee.** `performFileIoBlocking` picks a fixed test file by duration
   bucket and estimates iterations via constants (`durationMs/2`,
   `durationMs/5`, etc. — "ms per read", calibrated for cached-file reads),
   then distributes remaining time across iterations. This will drift with
   filesystem/OS page cache state and hardware, so `min-block-period-ms`/
   `max-block-period-ms` aren't a reliable contract for the `FILE_IO`
   operation type the way they are for `SLEEP`. Worth documenting as a known
   limitation (in `README.md`/`AGENTS.md`) so perf-test results aren't
   misread as precise, or recalibrating the constants against the actual
   target environment before relying on them.

## Low — polish

5. **Dead field:** `Simulator.cfg` (`pkg/blocking/simulator.go`) is stored in
   `New` but never read again — all tunables are cached into their own struct
   fields at construction time. Either remove the field or use it if a future
   need for live config re-reads comes up.

6. **No test coverage.** Zero `_test.go` files in the repo. Not urgent for a
   POC, but `blocking.Simulator`'s duration/iteration math (item 4) and
   `determineOperationType`'s validation logic are the two places most worth
   covering first if tests are added.

7. **`blockingHandler` ignores the error from `json.NewEncoder(w).Encode`**
   (`internal/server/handlers.go`). Low risk (encoding a small static struct
   essentially can't fail), but worth at least logging on error for
   consistency with the rest of the codebase's "never swallow errors" habit.
