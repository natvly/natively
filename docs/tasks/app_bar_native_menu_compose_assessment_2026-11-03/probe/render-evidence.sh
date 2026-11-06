#!/bin/sh
set -eu
cd "$(dirname "$0")/../evidence"
font_path=/System/Library/Fonts/Supplemental/Arial.ttf
ffmpeg -y -loglevel error \
  -i baseline-light-avatar.png -i expressive-light-avatar.png -i baseline-dark.png -i expressive-dark.png \
  -filter_complex "[0:v]crop=1280:1100:0:140,scale=640:550,pad=640:590:0:40:black,drawtext=fontfile=$font_path:text='AppCompat - Light / avatar':fontcolor=white:fontsize=22:x=12:y=10[a];[1:v]crop=1280:1100:0:140,scale=640:550,pad=640:590:0:40:black,drawtext=fontfile=$font_path:text='Official Compose - Light / avatar':fontcolor=white:fontsize=22:x=12:y=10[b];[2:v]crop=1280:1100:0:140,scale=640:550,pad=640:590:0:40:black,drawtext=fontfile=$font_path:text='AppCompat - Dark / icon':fontcolor=white:fontsize=22:x=12:y=10[c];[3:v]crop=1280:1100:0:140,scale=640:550,pad=640:590:0:40:black,drawtext=fontfile=$font_path:text='Official Compose - Dark / icon':fontcolor=white:fontsize=22:x=12:y=10[d];[a][b][c][d]xstack=inputs=4:layout=0_0|640_0|0_590|640_590[out]" \
  -map '[out]' -frames:v 1 comparison.png

for variant in baseline expressive; do
  ffmpeg -y -loglevel error -i "$variant-motion.mp4" \
    -vf "fps=4,scale=256:-2,crop=256:180:0:28,tile=8x4" \
    -frames:v 1 "$variant-motion-frames.png"
done
