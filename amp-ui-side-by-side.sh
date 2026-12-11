#!/usr/bin/env bash
# Puts two screen recordings of real Amp threads side by side, aligned on the moment the prompt was sent.
# Each panel's clock counts from its send and stops when that thread's final reply appears.
# Usage: amp-ui-side-by-side.sh <tuist.mov> <tuist_send_s> <tuist_done_s> <amp.mov> <amp_send_s> <amp_done_s> <speed> <out.mp4>
# The send/done times are read from the recordings (the prompt dialog closing, the final table appearing).
set -eu
tm="$1"; ts="$2"; td="$3"; am="$4"; as="$5"; ad="$6"; speed="$7"; out="$8"
font=/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf
tdur=$(awk "BEGIN{print $td-$ts}"); adur=$(awk "BEGIN{print $ad-$as}")
len=$(awk "BEGIN{m=($tdur>$adur)?$tdur:$adur; print m/$speed+3}")
# Thread column of a 2672x2062 Retina capture, scaled to one half of a 1920-wide frame.
crop="crop=1440:1760:616:0,scale=960:-2:flags=lanczos"
panel() { # <input index> <start> <duration> <title> <colour> <label>
  echo "[$1:v]trim=start=$2,setpts=(PTS-STARTPTS)/$speed,fps=30,$crop,pad=iw:ih+80:0:80:color=white,
drawtext=fontfile=$font:text='$4':fontcolor=0x24292f:fontsize=26:x=20:y=26,
drawtext=fontfile=$font:text='%{eif\:min(t*$speed\,$3)\:d} s':fontcolor=$5:fontsize=34:x=w-tw-20:y=20,
tpad=stop_mode=clone:stop_duration=600,drawbox=x=iw-2:y=0:w=2:h=ih:color=0xd0d7de:t=fill[$6]"
}
ffmpeg -y -loglevel error -i "$tm" -i "$am" -filter_complex "
$(panel 0 "$ts" "$tdur" "Amp orb on Tuist  ·  linux-medium" 0x1a7f37 a);
$(panel 1 "$as" "$adur" "Amp built-in orb  ·  a1.medium" 0xcf222e b);
[a][b]hstack,pad=iw:ih+50:0:0:color=white,
drawtext=fontfile=$font:text='Same prompt, same model (Opus 5.5), no project. Clock runs from send to final reply. Played at ${speed}x.':fontcolor=0x57606a:fontsize=20:x=20:y=h-36[v]" \
  -map "[v]" -t "$len" -c:v libx264 -pix_fmt yuv420p -crf 20 -movflags +faststart "$out"
echo "$out"
