# Tuist orbs vs Amp built-in orbs (Linux)

Amp threads can run in Amp's built-in orbs or in orbs hosted on Tuist's Linux sandboxes. This repository times the same real-world workflows on both, at the same size (4 vCPU / 8 GB), with scripts anyone can rerun.

**Result:** At the same 4 vCPU / 8 GB size, measured the same day, the Tuist orb cloned and built Redis **2.0× faster** (24.5 s against 47.9 s), finished a fresh-clone Gradle build **1.6× faster** (67.7 s against 108.0 s), and ran a cold Bazel build of abseil-cpp **1.5× faster** (194.0 s against 285.9 s), at a lower hourly price.

## Workflows

| Workflow | What is timed | Why it is realistic |
| --- | --- | --- |
| `redis` | Shallow clone of Redis `8.2.2`, then `make -j4` with its bundled jemalloc, Lua and hiredis | An agent picking up a C project and building it |
| `gradle-plugin` | Sparse clone of [tuist/tuist](https://github.com/tuist/tuist) at `e616531`, then `./gradlew assemble` of its Gradle plugin from an empty Gradle home: Gradle, every dependency, Kotlin and Java compilation | An agent picking up a Kotlin/JVM project in a fresh orb |
| `bazel-abseil` | Shallow clone of abseil-cpp `20250814.1`, then `bazel build //absl/...` (2,103 actions) with empty output base and caches | An agent building a large C++ codebase from scratch |

No workflow uses a remote cache, so both sides do the same work. The JDK and Bazel binaries are downloaded before the timer starts.

## Results

Measured on 2026-12-11. Times include the clone.

| Workflow | Amp `a1.medium` | Tuist orb, 4 CPUs / 8 GiB | Speed-up |
| --- | --- | --- | --- |
| `redis` | 47.9 s (49.3, 46.4, 47.9) | 24.5 s (23.6, 24.6, 24.5) | 2.0× |
| `gradle-plugin` | 108.0 s (104.9, 108.0, 110.1) | 67.7 s (60.4, 67.7, 79.3) | 1.6× |
| `bazel-abseil` | 285.9 s (280.6, 285.9, 293.1) | 194.0 s (172.1, 194.0, 207.8) | 1.5× |

Without the 4 CPU cap, as a thread on Tuist's `linux-medium` type runs, `redis` took 22.1 s (22.1, 22.7, 22.1), 2.2× faster than Amp. Its build uses 4 jobs, so only the link step uses the extra cores.

Cost of one run at each side's hourly price: `redis` $0.0044 on Amp ($0.0055 with its per-minute billing) and $0.0016 on the Tuist orb (metered by the millisecond); `gradle-plugin` $0.0099 on Amp ($0.011) and $0.0045 on the Tuist orb.

The side-by-side video is a separate recorded run on each side: 104.1 s on Amp and 61.5 s on Tuist.

Each cell is the median of three runs; every run's output is in [`results/`](results/).

## Machines

| | Amp built-in `a1.medium` | Tuist orb (`linux`) |
| --- | --- | --- |
| Size | 4 vCPU / 8 GB | 4 vCPU / 8 GiB billed as guaranteed; the guest of both `linux` and `linux-medium` sees 16 vCPUs and 16 GiB, so the capped runs use a 4 CPU / 8 GiB cgroup |
| CPU | Intel Xeon (Ice Lake), 4 vCPUs on 2 cores × 2 threads | AMD EPYC, one thread per core |
| OS and compiler | Debian 13, gcc 14.2.0 | Ubuntu 24.04, gcc 13.3.0 |
| Price per hour | $0.33 | $0.24 busy, $0.144 idle |

## Fairness

- **Same size.** The Tuist orb can burst to 16 vCPUs. Every Tuist run here is pinned to 4 CPUs and capped at 8 GiB of memory in a cgroup (`BENCH_CG=1`), so neither side gets more cores.
- **Same work.** Same commits, same Bazel and JDK versions, empty caches on both sides, no remote build cache.
- **Network is included.** Both workflows download from the internet during the timed part. Amp's orb downloads about 3× faster (about 320 MB/s against 115 MB/s), which helps Amp.
- **What a vCPU is.** Amp's 4 vCPUs are 2 physical cores with 2 threads each; the Tuist guest sees one thread per core. That is what each product sells, and it explains most of the gap.
- **One machine per side.** Each side ran on one orb, on one day. Results on other hosts can differ; rerun the scripts to check.
- **Different system compilers.** Each orb builds Redis with its own gcc: 14.2 on Amp, 13.3 on Tuist. That is what an agent gets on each, but part of the Redis gap could come from the compiler version; this was not isolated.
- **The Tuist runs varied more.** Its three Gradle runs spread from 60 s to 79 s, while Amp's stayed within 5 s. The medians are reported as measured.
- **The gap differs by day.** In a broader round on 2026-12-07 (below), the same builds were 2.1–2.7× faster on the Tuist orb. Since 2026-12-08, Tuist's hosts give each CI runner whole physical cores, even while it waits idle, so sandboxes share the remaining threads; on a crowded host a sandbox core runs about 45% slower. That explains why the Tuist runs here are slower and noisier than on 2026-12-07. This README compares only runs from the same day and reports them as measured.

A broader comparison (runnersbench, disk, memory, server compile, pricing at every size) is in [`docs/full-comparison.md`](docs/full-comparison.md).

## Run it yourself

```bash
# On a Tuist orb (cap it to the a1.medium size first):
BENCH_CG=1 ./run-all.sh tuist 3
# On an Amp built-in a1.medium:
./run-all.sh amp 3
```

`record.sh <workflow> <side>` records one run with [asciinema](https://asciinema.org) in real time; the side-by-side videos in [`recordings/`](recordings/) come from those casts.
