#!/usr/bin/env bash
# Puts two screen recordings of real Amp threads side by side in a Tuist-branded frame,
# aligned on the moment each prompt was sent. Each clock counts from its send and stops
# when that thread's final reply appears.
# Usage: amp-ui-side-by-side.sh <tuist.mov> <send_s> <done_s> <amp.mov> <send_s> <done_s> <speed> <frame.png> <mono.ttf> <out.mp4>
# The send/done times are read from the recordings (the prompt dialog closing, the final table
# appearing). frame.png is 1920x1200 with transparent 872x930 holes at (72,186) and (976,186).
set -eu
tm="$1"; ts="$2"; td="$3"; am="$4"; as="$5"; ad="$6"; speed="$7"; frame="$8"; mono="$9"; out="${10}"
tdur=$(awk "BEGIN{print $td-$ts}"); adur=$(awk "BEGIN{print $ad-$as}")
hold=2.5
len=$(awk "BEGIN{m=($tdur>$adur)?$tdur:$adur; print m/$speed+$hold}")
# Thread column of a 2672x2062 Retina capture, from the prompt to the final table.
crop="crop=1481:1580:596:110,scale=872:930:flags=lanczos"
panel() { # <input> <start> <label>
  echo "[$1:v]trim=start=$2,setpts=(PTS-STARTPTS)/$speed,fps=30,$crop,tpad=stop_mode=clone:stop_duration=600[$3]"
}
clock() { # <duration> <x right edge> <colour>
  echo "drawtext=fontfile=$mono:text='%{eif\:min(t*$speed\,$1)\:d}.%{eif\:mod(floor(min(t*$speed\,$1)*10)\,10)\:d} s':fontcolor=$3:fontsize=34:x=$2-tw:y=126"
}
ffmpeg -y -loglevel error -i "$tm" -i "$am" -loop 1 -i "$frame" -filter_complex "
$(panel 0 "$ts" a);
$(panel 1 "$as" b);
color=c=0xfdfdfd:s=1920x1200:r=30[bg];
[bg][a]overlay=72:186[x1];
[x1][b]overlay=976:186[x2];
[x2][2:v]overlay=0:0:shortest=1,
$(clock "$tdur" 944 0x7339ff),
$(clock "$adur" 1848 0x535659)[v]" \
  -map "[v]" -t "$len" -c:v libx264 -pix_fmt yuv420p -crf 18 -movflags +faststart "$out"
echo "$out"
