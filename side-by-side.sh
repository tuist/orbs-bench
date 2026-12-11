#!/usr/bin/env bash
# Renders two asciinema casts side by side as an MP4, both sped up by the same factor.
# Each side shows its real elapsed time, which stops when that side's run ends.
# Usage: side-by-side.sh <workflow> [speed]   reads recordings/<workflow>-{tuist,amp}.cast
# Needs agg (github.com/asciinema/agg) and ffmpeg with drawtext.
set -eu
wf="$1"; speed="${2:-4}"; d="$(cd "$(dirname "$0")" && pwd)"; r="$d/recordings"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
font=/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf

for side in tuist amp; do
  # Idle time is not trimmed: the video keeps real timing, only sped up.
  agg --idle-time-limit 100000 --last-frame-duration 0 --speed "$speed" --font-size 14 \
    --theme github-dark "$r/$wf-$side.cast" "$tmp/$side.gif" >/dev/null 2>"$tmp/agg.log" ||
    { cat "$tmp/agg.log"; exit 1; }
done

title_tuist="Tuist orb  ·  4 vCPU / 8 GiB"
title_amp="Amp built-in orb (a1.medium)  ·  4 vCPU / 8 GB"
panel() { # <input> <title> <label>
  echo "[$1:v]fps=30,scale=960:-2:flags=lanczos,pad=iw:ih+70:0:70:color=0x0d1117,
drawtext=fontfile=$font:text='$2':fontcolor=white:fontsize=24:x=20:y=22,
drawtext=fontfile=$font:text='%{eif\:t*$speed\:d} s':fontcolor=0x3fb950:fontsize=30:x=w-tw-20:y=18,
tpad=stop_mode=clone:stop_duration=600[$3]"
}
ffmpeg -y -loglevel error -i "$tmp/tuist.gif" -i "$tmp/amp.gif" -filter_complex "
$(panel 0 "$title_tuist" a);
$(panel 1 "$title_amp" b);
[a][b]hstack=shortest=0,pad=iw+0:ih+50:0:0:color=0x0d1117,
drawtext=fontfile=$font:text='Same script, empty caches, no remote cache.  Played at ${speed}x.':fontcolor=0x8b949e:fontsize=20:x=20:y=h-36[v]" \
  -map "[v]" -c:v libx264 -pix_fmt yuv420p -crf 22 -movflags +faststart \
  -t "$(python3 - "$r/$wf-tuist.cast" "$r/$wf-amp.cast" "$speed" <<'PY'
import json, sys
def dur(p):
    t = 0.0
    with open(p) as f:
        head = json.loads(f.readline())
        for line in f:
            e = json.loads(line)
            t = t + e[0] if head.get("version") == 3 else e[0]
    return t
print(max(dur(sys.argv[1]), dur(sys.argv[2])) / float(sys.argv[3]) + 3)
PY
)" "$r/$wf-side-by-side.mp4"
echo "$r/$wf-side-by-side.mp4"
