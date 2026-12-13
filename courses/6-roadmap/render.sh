#!/usr/bin/env bash
# Render course 6 (The journey so far, and the road ahead: r1, r2), and collect the
# finished videos, subtitles and scripts. With both parts rendered, it also joins them
# into one video: videos/r_full.mp4.
#
#   ./render.sh              1080p, 30 fps (final quality), every lesson
#   ./render.sh preview      480p, 15 fps  (fast, for checking changes)
#   ./render.sh h r2         only this part (any quality)
#
# Output:  videos/<lesson>.mp4 + videos/<lesson>.srt,  scripts/<lesson>.md
#
# If kokoro-onnx is installed (see add_audio.py), the spoken narration is added
# to each new video. Set TTS_PYTHON to the python that has it (default: python3)
# and KOKORO_DIR to the folder with the model files (default: .kokoro).
set -euo pipefail
cd "$(dirname "$0")"

LESSONS=(
  "r1_the_journey.py     R1_TheJourney     r1_the_journey"
  "r2_the_road_ahead.py  R2_TheRoadAhead   r2_the_road_ahead"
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
  num=${name%%_*}                       # c3, m5, ...
  course=${num:0:1}
  if [ ${#ONLY[@]} -gt 0 ] && [[ ! " ${ONLY[*]} " =~ " $num " ]] && [[ ! " ${ONLY[*]} " =~ " $course " ]]; then
    continue
  fi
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
# both parts as one video (the subtitles stay per part)
if [ $fail -eq 0 ] && [ -f videos/r1_the_journey.mp4 ] && [ -f videos/r2_the_road_ahead.mp4 ]; then
  printf "file '%s'\n" r1_the_journey.mp4 r2_the_road_ahead.mp4 > videos/r_full.txt
  ffmpeg -v error -y -f concat -safe 0 -i videos/r_full.txt -c copy videos/r_full.mp4 \
    && echo "done:   videos/r_full.mp4 (both parts)"
  rm -f videos/r_full.txt
fi
exit $fail
