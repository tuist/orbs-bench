#!/usr/bin/env bash
# Records one workflow run as an asciinema cast, in real time (no idle-time limit).
# Usage: record.sh <workflow> <side>   e.g. BENCH_CG=1 ./record.sh gradle-plugin tuist
# Needs asciinema 3 on PATH. Writes recordings/<workflow>-<side>.cast.
set -eu
wf="$1"; side="$2"; d="$(cd "$(dirname "$0")" && pwd)"
export TERM=xterm-256color
asciinema rec --headless --overwrite --window-size 110x32 -f asciicast-v2 \
  -c "bash $d/workflows/$wf.sh $side-rec" "$d/recordings/$wf-$side.cast"
