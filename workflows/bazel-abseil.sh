#!/usr/bin/env bash
# Workflow: an agent clones abseil-cpp and builds all of it with Bazel, starting cold.
# Timed: shallow clone, then `bazel build //absl/...` (2,103 actions) with an empty output base,
# disk cache and repository cache. No remote cache on either side.
# Untimed setup: bazelisk and the Bazel 8.4.2 binary.
# Usage: bazel-abseil.sh <label>
source "$(dirname "$0")/common.sh"
label="$1"; RESULTS="$OUT/bazel-abseil-$label.txt"; : > "$RESULTS"
export USE_BAZEL_VERSION=8.4.2
BZ="$W/bazelisk"
[ -x "$BZ" ] || { curl -fsSL -o "$BZ" https://github.com/bazelbuild/bazelisk/releases/download/v1.27.0/bazelisk-linux-amd64 && chmod +x "$BZ"; }
"$BZ" version >/dev/null 2>&1
[ -d "$W/abseil" ] && (cd "$W/abseil" && "$BZ" shutdown >/dev/null 2>&1)
rm -rf "$W/abseil" "$W/bzcache" "$W/bzrepo" "$HOME/.cache/bazel/_bazel_$(whoami)"/[0-9a-f]*

limit_to_medium
machine_line | tee -a "$RESULTS"
total_s=$(date +%s.%N)
step clone git clone -q --depth 1 --branch 20250814.1 https://github.com/abseil/abseil-cpp "$W/abseil"
cd "$W/abseil"
step build "$BZ" build --disk_cache="$W/bzcache" --repository_cache="$W/bzrepo" --curses=no //absl/...
total=$(awk "BEGIN{printf \"%.1f\", $(date +%s.%N) - $total_s}")
printf '\033[1;33mTOTAL %ss\033[0m\n' "$total"; echo "TOTAL $total" >> "$RESULTS"
"$BZ" shutdown >/dev/null 2>&1
