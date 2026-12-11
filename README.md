# Tuist orbs vs Amp built-in orbs (Linux)

Amp threads can run in Amp's built-in orbs or in orbs hosted on Tuist's Linux sandboxes. This repository times the same real-world workflows on both, at the same size (4 vCPU / 8 GB), with scripts anyone can rerun.

**Result:** At the same 4 vCPU / 8 GB size, measured the same day, the Tuist orb finished a fresh-clone Gradle build **1.6× faster** (67.7 s against 108.0 s) and a cold Bazel build of abseil-cpp **1.5× faster** (194.0 s against 285.9 s), at a lower hourly price.

## Workflows

| Workflow | What is timed | Why it is realistic |
| --- | --- | --- |
| `gradle-plugin` | Sparse clone of [tuist/tuist](https://github.com/tuist/tuist) at `e616531`, then `./gradlew assemble` of its Gradle plugin from an empty Gradle home: Gradle, every dependency, Kotlin and Java compilation | An agent picking up a Kotlin/JVM project in a fresh orb |
| `bazel-abseil` | Shallow clone of abseil-cpp `20250814.1`, then `bazel build //absl/...` (2,103 actions) with empty output base and caches | An agent building a large C++ codebase from scratch |

Neither workflow uses a remote cache, so both sides do the same work. The JDK and Bazel binaries are downloaded before the timer starts.

## Results

Measured on 2026-12-11. Times include the clone.

| Workflow | Amp `a1.medium` | Tuist orb, 4 CPUs / 8 GiB | Speed-up |
| --- | --- | --- | --- |
| `gradle-plugin` | 108.0 s (104.9, 108.0, 110.1) | 67.7 s (60.4, 67.7, 79.3) | 1.6× |
| `bazel-abseil` | 285.9 s (280.6, 285.9, 293.1) | 194.0 s (172.1, 194.0, 207.8) | 1.5× |

Cost of one `gradle-plugin` run at each side's hourly price: $0.0099 on Amp ($0.011 with its per-minute billing) and $0.0045 on the Tuist orb.

The side-by-side video is a separate recorded run on each side: 104.1 s on Amp and 61.5 s on Tuist.

Each cell is the median of three runs; every run's output is in [`results/`](results/).

## Machines

| | Amp built-in `a1.medium` | Tuist orb (`linux`) |
| --- | --- | --- |
| Size | 4 vCPU / 8 GB | 4 vCPU / 8 GiB (guest sees 16 vCPUs; runs capped to 4 CPUs and 8 GiB with a cgroup) |
| CPU | Intel Xeon (Ice Lake), 4 vCPUs on 2 cores × 2 threads | AMD EPYC, one thread per core |
| Price per hour | $0.33 | $0.24 busy, $0.144 idle |

## Fairness

- **Same size.** The Tuist orb can burst to 16 vCPUs. Every Tuist run here is pinned to 4 CPUs and capped at 8 GiB of memory in a cgroup (`BENCH_CG=1`), so neither side gets more cores.
- **Same work.** Same commits, same Bazel and JDK versions, empty caches on both sides, no remote build cache.
- **Network is included.** Both workflows download from the internet during the timed part. Amp's orb downloads about 3× faster (about 320 MB/s against 115 MB/s), which helps Amp.
- **What a vCPU is.** Amp's 4 vCPUs are 2 physical cores with 2 threads each; the Tuist guest sees one thread per core. That is what each product sells, and it explains most of the gap.
- **One machine per side.** Each side ran on one orb, on one day. Results on other hosts can differ; rerun the scripts to check.
- **The Tuist runs varied more.** Its three Gradle runs spread from 60 s to 79 s, while Amp's stayed within 5 s. The medians are reported as measured.
- **The gap differs by day.** In a broader round on 2026-12-07 (below), the same builds were 2.1–2.7× faster on the Tuist orb. Both sides ran faster or slower on different days, so this README compares only runs from the same day.

A broader comparison (runnersbench, disk, memory, server compile, pricing at every size) is in [`docs/full-comparison.md`](docs/full-comparison.md).

## Run it yourself

```bash
# On a Tuist orb (cap it to the a1.medium size first):
BENCH_CG=1 ./run-all.sh tuist 3
# On an Amp built-in a1.medium:
./run-all.sh amp 3
```

`record.sh <workflow> <side>` records one run with [asciinema](https://asciinema.org) in real time; the side-by-side videos in [`recordings/`](recordings/) come from those casts.
