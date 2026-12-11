#!/usr/bin/env bash
# Workflow: an agent clones Redis and builds it.
# Timed: shallow clone of Redis 8.2.2, then `make -j4` (the bundled jemalloc, Lua and hiredis included).
# Needs gcc and make, which both orbs ship with. Nothing is downloaded before the timer.
# Usage: redis.sh <label>
source "$(dirname "$0")/common.sh"
label="$1"; RESULTS="$OUT/redis-$label.txt"; : > "$RESULTS"
rm -rf "$W/redis"

limit_to_medium
machine_line | tee -a "$RESULTS"
echo "gcc $(gcc -dumpfullversion) make $(make --version | head -1 | awk '{print $3}')" | tee -a "$RESULTS"
total_s=$(date +%s.%N)
step clone git clone -q --depth 1 --branch 8.2.2 https://github.com/redis/redis "$W/redis"
cd "$W/redis"
step build make -j4
step check ./src/redis-server --version
total=$(awk "BEGIN{printf \"%.1f\", $(date +%s.%N) - $total_s}")
printf '\033[1;33mTOTAL %ss\033[0m\n' "$total"; echo "TOTAL $total" >> "$RESULTS"
