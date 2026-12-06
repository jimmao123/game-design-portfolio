#!/usr/bin/env bash
# Usage: Tools/render_walkthrough.sh [every=0] [W=1920] [H=1080]
#  every>0 -> preview jpgs every Nth frame; 0 -> full scene_raw.mp4
PROJ="D:/生化危机白盒/Unity白盒/RE9_CareCenter_Whitebox"
UNITY="${UNITY:-D:/UnityEditors/6000.3.26f1/Editor/Unity.exe}"
FF="${FFMPEG:-$(python -c 'import imageio_ffmpeg;print(imageio_ffmpeg.get_ffmpeg_exe())')}"
OUT="${OUT:-$PROJ/WalkthroughOut}"
LOG="$OUT/unity_render.log"; mkdir -p "$OUT"
"$UNITY" -batchmode -projectPath "$PROJ" -executeMethod RE9Whitebox.WalkthroughRenderer.Batch \
  -wtRoute "$PROJ/Tools/walkthrough_route.json" -wtOut "$OUT" -wtFfmpeg "$FF" \
  -wtEvery "${1:-0}" -wtW "${2:-1920}" -wtH "${3:-1080}" -logFile "$LOG" -force-d3d11 -quit
rc=$?; grep -E "^\[Walkthrough\]|error CS" "$LOG"; exit $rc
