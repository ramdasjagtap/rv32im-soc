#!/usr/bin/env bash
# Render every lesson and collect the finished videos, subtitles and scripts.
#
#   ./render.sh            1080p, 30 fps (final quality)
#   ./render.sh preview    480p, 15 fps  (fast, for checking changes)
#   ./render.sh h 3        only lesson 3 (any quality, any list of numbers)
#
# Output:  videos/NN_name.mp4 + videos/NN_name.srt,  scripts/NN_name.md
#
# If kokoro-onnx is installed (see add_audio.py), the spoken narration is added
# to each new video. Set TTS_PYTHON to the python that has it (default: python3)
# and KOKORO_DIR to the folder with the model files (default: .kokoro).
set -euo pipefail
cd "$(dirname "$0")"

LESSONS=(
  "l1_why_pipeline.py      L1_WhyPipeline       01_why_pipeline"
  "l2_what_is_pipelining.py L2_WhatIsPipelining 02_what_is_pipelining"
  "l3_cut_into_stages.py   L3_CutIntoStages     03_cut_into_stages"
  "l4_travelling_signals.py L4_TravellingSignals 04_travelling_signals"
  "l5_data_hazards.py      L5_DataHazards       05_data_hazards"
  "l6_control_hazards.py   L6_ControlHazards    06_control_hazards"
  "l7_verilog_recipe.py    L7_VerilogRecipe     07_verilog_recipe"
)

case "${1:-h}" in
  preview|l) FLAGS=(-ql) ;;
  m)         FLAGS=(-qm) ;;
  *)         FLAGS=(-r 1920,1080 --fps 30) ;;
esac
shift || true
ONLY=("$@")

mkdir -p videos scripts logs
pids=()
for entry in "${LESSONS[@]}"; do
  read -r file cls name <<<"$entry"
  num=$((10#${name%%_*}))
  if [ ${#ONLY[@]} -gt 0 ] && [[ ! " ${ONLY[*]} " =~ " $num " ]]; then continue; fi
  (
    manim "${FLAGS[@]}" --media_dir "media/$name" "$file" "$cls" >"logs/$name.log" 2>&1 \
      || { echo "FAILED: $name (see logs/$name.log)"; exit 1; }
    mp4=$(find "media/$name/videos/${file%.py}" -name "$cls.mp4" -not -path "*partial*" -printf '%T@ %p\n' \
          | sort -n | tail -1 | cut -d' ' -f2)
    cp "$mp4" "videos/$name.mp4"
    cp "${mp4%.mp4}.srt" "videos/$name.srt"
    if "${TTS_PYTHON:-python3}" -c "import kokoro_onnx, soundfile" 2>/dev/null; then
      "${TTS_PYTHON:-python3}" add_audio.py "videos/$name.mp4" >>"logs/$name.log" 2>&1 \
        || echo "audio FAILED: $name (see logs/$name.log)"
    else
      echo "note:   kokoro-onnx not found, videos/$name.mp4 has no voice (see add_audio.py)"
    fi
    echo "done:   videos/$name.mp4"
  ) &
  pids+=($!)
done
fail=0
for p in "${pids[@]}"; do wait "$p" || fail=1; done
exit $fail
