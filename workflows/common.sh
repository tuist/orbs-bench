# Shared helpers. Source from a workflow script.
# BENCH_CG=1 moves the shell into a 4 CPU / 8 GiB cgroup (used on Tuist orbs, whose guest
# sees 16 vCPUs; Amp's a1.medium already has 4 vCPUs and 8 GB).
set -uo pipefail
W="${BENCH_W:-$HOME/orbs-bench-work}"
OUT="${BENCH_OUT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/results}"
mkdir -p "$W" "$OUT"

limit_to_medium() {
  [ "${BENCH_CG:-0}" = 1 ] || return 0
  local cg=/sys/fs/cgroup/bench
  sudo mkdir -p $cg
  echo "+cpuset +memory +cpu" | sudo tee /sys/fs/cgroup/cgroup.subtree_control >/dev/null
  echo 0-3 | sudo tee $cg/cpuset.cpus >/dev/null
  echo 8G | sudo tee $cg/memory.max >/dev/null
  echo $$ | sudo tee $cg/cgroup.procs >/dev/null
}

machine_line() {
  echo "machine nproc=$(nproc) mem_kb=$(awk '/MemTotal/{print $2}' /proc/meminfo) cpu=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | xargs) cgroup=${BENCH_CG:-0} mem_max=$(cat /sys/fs/cgroup/bench/memory.max 2>/dev/null || echo none) date=$(date -u +%FT%TZ)"
}

# step <label> <command...>: runs the command with its output shown, then prints a RESULT line.
step() {
  local name="$1"; shift
  printf '\n\033[1;36m$ %s\033[0m\n' "$*"
  local s=$(date +%s.%N); "$@"; local rc=$?; local e=$(date +%s.%N)
  local secs=$(awk "BEGIN{printf \"%.1f\", $e - $s}")
  printf '\033[1;32mRESULT %s %ss rc=%s\033[0m\n' "$name" "$secs" "$rc"
  echo "RESULT $name $secs rc=$rc" >> "$RESULTS"
}
