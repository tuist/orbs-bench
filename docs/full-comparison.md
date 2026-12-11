# Full comparison, 2026-12-07

This is the broader round behind the headline workflows: raw machine speed, CI workloads, build systems, disk, network and price. Both sides ran the same scripts on 2026-12-07: a Tuist orb capped to 4 CPUs and 8 GiB in a cgroup, and an Amp built-in `a1.medium`. A first round favoured the Tuist orb in a few ways; those were removed and rerun on both sides (see [Fairness audit](#fairness-audit)). The numbers below are from the second round.

## Summary

| | Amp `a1.medium` | Tuist, 4 CPUs / 8 GiB | Tuist, bursting to 16 vCPUs |
| --- | --- | --- | --- |
| Price per hour while running | $0.33 | $0.24 busy, $0.144 idle | up to $0.816 |
| CPU, one thread (events/s) | 2,734 | 6,633 (2.4×) | 6,890 |
| runnersbench job without the type check (s) | 131.6 | 60.0 (2.2×) | 29.8 (4.4×) |
| Bazel abseil, cold (s) | 297.4 | 142.3 (2.1×) | 64.8 (4.6×) |
| Gradle `tuist/gradle` assemble, cold (s) | 145.6 | 54.0 (2.7×) | ~55 (2.7×) |
| Elixir server compile from source, no caches (s) | ~309 | ~148 (2.1×) | ~90 (3.4×) |
| Elixir `mix compile`, one file touched (s) | 10.0 | 3.4 (2.9×) | 3.3 (3.0×) |
| Download (MB/s) | 324 (one run 40) | 114 | 115 |

Amp's orb is ahead on download speed and disk size (60 GB against a 10 GB workspace disk).

## Raw performance (runnersbench)

[runnersbench](https://github.com/lockyer-labs/runnersbench) `bench/run.py` at `ba7854d`, three runs per column, medians, work directory on each orb's persistent ext4 disk. Docker and cache steps only run on GitHub Actions and were skipped.

| Metric | Amp `a1.medium` | Tuist, 4 CPUs / 8 GiB | Tuist, burst (16) |
| --- | --- | --- | --- |
| CPU 1 thread (events/s) | 2,734 | 6,633 | 6,890 |
| CPU all threads (events/s) | 10,900 | 26,360 | 99,687 |
| Memory (MiB/s) | 24,799 | 20,197 | 20,559 |
| Download (MB/s) | 324 (runs: 324, 40, 352) | 114 | 115 |
| SQLite compile, 1 thread (s) | 28.6 | 12.7 | 11.6 |
| Redis build (s) | 50.3 | 24.1 | 10.1 |
| PostHog lint (s) | 11.2 | 4.8 | 1.8 |
| PostHog type check (s) | killed: out of memory | 20.8 | 10.7 |
| Zod tests (s) | 70.1 | 31.1 | 17.9 |
| Job without the type check (s) | 131.6 | 60.0 | 29.8 |

PostHog's type check (ty) needs about 7 GB. Amp caps the agent's workload at 6 GiB on its 8 GB machine, and ty was killed for running out of memory in all three runs. Under the Tuist orb's 8 GiB cap it finished.

Disk, direct I/O on each orb's persistent disk:

| Metric | Amp `a1.medium` | Tuist workspace disk |
| --- | --- | --- |
| Sequential write (MB/s) | 630 (one run 253) | 840–876 |
| Sequential read (MB/s) | 623 (one run 285) | 4,821–4,941 |
| 4k random read (IOPS) | 47.9k | 610k–637k |
| 4k random write (IOPS) | 48.3k | 172k–234k |
| fsync (writes/s) | 2,066 | 45,000 |

## Build systems

Every cold run starts from an empty Gradle home, Bazel output base and caches, or `_build`.

| Workload | Amp `a1.medium` | Tuist, 4 CPUs / 8 GiB | Tuist, burst (16) |
| --- | --- | --- | --- |
| Bazel 8.4.2, abseil-cpp `//absl/...`, cold | 297.4 s | 142.3 s | 64.8 s |
| Bazel, after `clean --expunge`, warm disk cache | 12.0 s | 4.9 s | 3.7 s |
| Bazel no-op rebuild | 0.8 s | 0.5 s | 0.3 s |
| Gradle 9.9.3 `assemble`, empty Gradle home | 145.6 s | 54.0 s | 53.9–56.0 s |
| Gradle, fresh daemon, warm local build cache | 9.8 s | 4.4 s | 4.3 s |
| Gradle, warm daemon, `--rerun-tasks` | 43.0 s | 20.6 s | 17.4–17.9 s |
| Elixir dependencies from source (`mix deps.compile`) | 169.3–177.8 s | 89.1–91.6 s | 47.2–58.0 s |
| Elixir app (`mix compile`) after that | 133.8–137.7 s | 56.9–58.7 s | 34.1–41.2 s |
| Elixir `mix compile`, one file touched | 10.0 s | 3.4 s | 3.3 s |

## Price at each size

Tuist: $0.048 per vCPU-hour and $0.006 per GiB-hour, metered by the millisecond on max(used, guaranteed) CPU, from usage reports about every 30 s, with 1 vCPU guaranteed per 4 GiB. Amp: [ampcode.com/docs/orbs](https://ampcode.com/docs/orbs). On Amp Enterprise workspaces, Amp also charges for self-hosted orbs, so there a Tuist orb costs both bills.

| Size | Shape | Amp built-in | Tuist idle | Tuist with the shape's vCPUs busy |
| --- | --- | --- | --- | --- |
| tiny | 1 / 2 GB | $0.08 | $0.036 | $0.060 |
| small | 2 / 4 GB | $0.17 | $0.072 | $0.120 |
| medium | 4 / 8 GB | $0.33 | $0.144 | $0.240 |
| large | 8 / 16 GB | $0.66 | $0.288 | $0.480 |
| xxlarge | 16 / 32 GB | $1.32 | $0.576 | $0.960 |

## Fairness audit

| Possible bias | Finding | What we did |
| --- | --- | --- |
| Remote Gradle build cache | 0 tasks came from a cache on either side | Nothing to fix |
| Dependency snapshots from the Tuist orb's prebuild | Made the cold Elixir compile look 6× faster | Rerun on both sides with no cache endpoint and an empty cache directory: 2.1× |
| runnersbench work directory in RAM (`/tmp` is tmpfs on Tuist) | About 4% faster | Rerun on the ext4 disk |
| CPU cap without a memory cap | Small | Rerun in a 4 CPU / 8 GiB cgroup |
| Network-heavy steps | Amp downloads about 3× faster | Kept: part of each product |
| vCPU = hyperthread on Amp, full core on Tuist | Favours Tuist | Kept: what each sells |
| Burst depends on idle neighbours | 88k–103k events/s across runs | Reported in its own column |
| One machine per side, one day | Not averaged across hosts | Not fixed; the headline workflows were rerun on another day |
