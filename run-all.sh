#!/usr/bin/env bash
# Usage: run-all.sh <side> [runs]   e.g. BENCH_CG=1 ./run-all.sh tuist 3
side="$1"; runs="${2:-3}"; d="$(cd "$(dirname "$0")" && pwd)"
for n in $(seq 1 "$runs"); do
  bash "$d/workflows/redis.sh" "$side-$n" > "$d/results/redis-$side-$n.log" 2>&1
  bash "$d/workflows/gradle-plugin.sh" "$side-$n" > "$d/results/gradle-plugin-$side-$n.log" 2>&1
  bash "$d/workflows/bazel-abseil.sh"  "$side-$n" > "$d/results/bazel-abseil-$side-$n.log" 2>&1
  bash "$d/workflows/django-postgres.sh" "$side-$n" > "$d/results/django-postgres-$side-$n.log" 2>&1
done
grep -H -E "TOTAL|RESULT" "$d"/results/*-"$side"-*.txt
