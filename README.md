# Tuist orbs vs Amp built-in orbs (Linux)

Amp threads can run in Amp's built-in orbs or in orbs hosted on [Tuist's Linux sandboxes](https://tuist.dev/en/docs/guides/features/sandboxes/amp). This repository times the same real-world workflows on both, at the same size (4 vCPU / 8 GB), with scripts anyone can rerun.

**Result:** At the same 4 vCPU / 8 GB size, measured the same day, the Tuist orb cloned and built Redis **2.0× faster** (24.5 s against 47.9 s), finished a fresh-clone Gradle build **1.6× faster** (67.7 s against 108.0 s), ran a cold Bazel build of abseil-cpp **1.5× faster** (194.0 s against 285.9 s), and ran a Postgres-backed Django test suite **1.5× faster** (13.5 s against 19.9 s). Each run cost less than half as much.

## In a real Amp thread

[`recordings/redis-amp-ui-4x-card.mp4`](recordings/redis-amp-ui-4x-card.mp4) shows two Amp threads with the same prompt and the same model, with no project: one on a Tuist `linux-medium` orb, one on an Amp built-in `a1.medium`. The agent clones Redis 8.2.2, builds it with `make -j4`, starts the server, and runs `redis-benchmark`. Each side was screen-recorded separately and the two recordings were aligned on the moment the prompt was sent, then played at 4×. [`amp-ui-side-by-side.sh`](amp-ui-side-by-side.sh) composes them.

| | Tuist `linux-medium` | Amp `a1.medium` |
| --- | --- | --- |
| `make -j4`, as reported by `time` in the thread | 17.8 s | 38.2 s (2.1× slower) |
| Whole thread, from send to the final reply | 59.1 s | 82.1 s |
| Cost of the run at list price | $0.004 | $0.011 |

The whole-thread time includes the model's own time, which is the same on both sides, so the gap there is smaller than the build gap. The Tuist orb here was not capped to 4 CPUs; `make -j4` runs 4 jobs, so only the link step can use more cores. Costs: Tuist at $0.24/h with 4 vCPUs busy, metered by the millisecond; Amp at $0.33/h, billed per minute (2 minutes).

## Workflows

| Workflow | What is timed | Why it is realistic |
| --- | --- | --- |
| `redis` | Shallow clone of Redis `8.2.2`, then `make -j4` with its bundled jemalloc, Lua and hiredis | An agent picking up a C project and building it |
| `gradle-plugin` | Sparse clone of [tuist/tuist](https://github.com/tuist/tuist) at `e616531`, then `./gradlew assemble` of its Gradle plugin from an empty Gradle home: Gradle, every dependency, Kotlin and Java compilation | An agent picking up a Kotlin/JVM project in a fresh orb |
| `bazel-abseil` | Shallow clone of abseil-cpp `20250814.1`, then `bazel build //absl/...` (2,103 actions) with empty output base and caches | An agent building a large C++ codebase from scratch |
| `django-postgres` | 16 test apps from Django 5.2.20's own suite against a local PostgreSQL 17 with default durability settings, 4 processes. Control: the same tests on in-memory SQLite | An agent running a web app's database-backed tests |

No workflow uses a remote cache, so both sides do the same work. The JDK, Bazel, PostgreSQL binaries and Django's Python environment are set up before the timer starts.

## Results

Measured on 2026-12-11. Times include the clone.

| Workflow | Amp `a1.medium` | Tuist orb, 4 CPUs / 8 GiB | Speed-up |
| --- | --- | --- | --- |
| `redis` | 47.9 s (49.3, 46.4, 47.9) | 24.5 s (23.6, 24.6, 24.5) | 2.0× |
| `gradle-plugin` | 108.0 s (104.9, 108.0, 110.1) | 67.7 s (60.4, 67.7, 79.3) | 1.6× |
| `bazel-abseil` | 285.9 s (280.6, 285.9, 293.1) | 194.0 s (172.1, 194.0, 207.8) | 1.5× |
| `django-postgres`, PostgreSQL | 19.9 s (18.4, 19.9, 20.3) | 13.5 s (13.5, 18.0, 9.9) | 1.5× |
| `django-postgres`, SQLite control | 8.6 s (8.4, 8.6, 8.7) | 5.9 s (6.9, 5.9, 4.2) | 1.5× |

The Django suite is 1.5× faster on both databases, so the gap there comes from the CPU, not from the Tuist orb's faster disk.

Without the 4 CPU cap, as a thread on Tuist's `linux-medium` type runs, `redis` took 22.1 s (22.1, 22.7, 22.1), 2.2× faster than Amp.

Cost of one run at each side's hourly price: `redis` $0.0044 on Amp ($0.0055 with its per-minute billing) and $0.0016 on the Tuist orb (metered by the millisecond); `gradle-plugin` $0.0099 on Amp ($0.011) and $0.0045 on the Tuist orb.

Each cell is the median of three runs; every run's output is in [`results/`](results/).

## Machines

| | Amp built-in `a1.medium` | Tuist orb (`linux-medium`) |
| --- | --- | --- |
| Size | 4 vCPU / 8 GB | 8 GiB with 2 guaranteed vCPUs, bursting to 16 vCPUs when the host has idle cores. The guest sees 16 vCPUs and 16 GiB, so the capped runs use a 4 CPU / 8 GiB cgroup |
| CPU | Intel Xeon (Ice Lake), 4 vCPUs on 2 cores × 2 threads | AMD EPYC, one thread per core |
| OS and compiler | Debian 13, gcc 14.2.0 | Ubuntu 24.04, gcc 13.3.0 |
| Price per hour | $0.33 | $0.144 idle, $0.24 with 4 vCPUs busy |

## Fairness

- **Same size.** The Tuist orb can burst to 16 vCPUs. Every Tuist run in the results table is pinned to 4 CPUs and capped at 8 GiB of memory in a cgroup (`BENCH_CG=1`), so neither side gets more cores. The Amp-thread recording and the `linux-medium` row are uncapped and labelled as such.
- **Same work.** Same commits, same Bazel, JDK and PostgreSQL versions, empty caches on both sides, no remote build cache.
- **Network is included.** The workflows download from the internet during the timed part. Amp's orb downloads about 3× faster (about 320 MB/s against 115 MB/s), which helps Amp.
- **What a vCPU is.** Amp's 4 vCPUs are 2 physical cores with 2 threads each; the Tuist guest sees one thread per core. That is what each product sells, and it explains most of the gap.
- **One machine per side.** Each side ran on one orb, on one day. Results on other hosts can differ; rerun the scripts to check.
- **Different system compilers.** Each orb builds Redis with its own gcc: 14.2 on Amp, 13.3 on Tuist. That is what an agent gets on each, but part of the Redis gap could come from the compiler version; this was not isolated.
- **The Tuist runs varied more.** Its three Gradle runs spread from 60 s to 79 s and its Django runs from 10 s to 18 s, while Amp's stayed within a few seconds. The medians are reported as measured.
- **The gap differs by day.** In a broader round on 2026-12-07, the same builds were 2.1–2.7× faster on the Tuist orb. Since 2026-12-08, Tuist's hosts give each CI runner whole physical cores, even while it waits idle, so sandboxes share the remaining threads; on a crowded host a sandbox core runs about 45% slower. That explains why the Tuist runs here are slower and noisier than on 2026-12-07. This README compares only runs from the same day and reports them as measured.

A broader comparison (runnersbench, disk, memory, server compile, pricing at every size) is in [`docs/full-comparison.md`](docs/full-comparison.md).

## Run it yourself

```bash
# On a Tuist orb (cap it to the a1.medium size first):
BENCH_CG=1 ./run-all.sh tuist 3
# On an Amp built-in a1.medium:
./run-all.sh amp 3
```

`record.sh <workflow> <side>` records one run with [asciinema](https://asciinema.org) in real time; [`side-by-side.sh`](side-by-side.sh) turns two casts into a video such as [`recordings/gradle-plugin-side-by-side.mp4`](recordings/gradle-plugin-side-by-side.mp4).

## Use Tuist orbs in Amp

[Tuist's Amp guide](https://tuist.dev/en/docs/guides/features/sandboxes/amp) connects Tuist's sandboxes to an Amp workspace as a self-hosted orb provider.
