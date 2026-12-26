#!/usr/bin/env bash
# Render course 7 (Finish your microcontroller: u0 to u8), and collect the finished
# videos, subtitles and scripts.
#
#   ./render.sh              1080p, 30 fps (final quality), every lesson
#   ./render.sh preview      480p, 15 fps  (fast, for checking changes)
#   ./render.sh h u2         only this part (any quality)
#
# Output:  videos/<lesson>.mp4 + videos/<lesson>.srt,  scripts/<lesson>.md
#
# If kokoro-onnx is installed (see add_audio.py), the spoken narration is added
# to each new video. Set TTS_PYTHON to the python that has it (default: python3)
# and KOKORO_DIR to the folder with the model files (default: .kokoro).
set -euo pipefail
cd "$(dirname "$0")"

LESSONS=(
  "u0_where_you_are.py         U0_WhereYouAre          u0_where_you_are"
  "u1_done_interrupts.py       U1_DoneInterrupts       u1_done_interrupts"
  "u2_interrupt_controller.py  U2_InterruptController  u2_interrupt_controller"
  "u3_pwm.py                   U3_Pwm                  u3_pwm"
  "u4_block_ram.py             U4_BlockRam             u4_block_ram"
  "u5_adc.py                   U5_Adc                  u5_adc"
  "u6_dma.py                   U6_Dma                  u6_dma"
  "u7_finish.py                U7_Finish               u7_finish"
  "u8_the_whole_story.py       U8_TheWholeStory        u8_the_whole_story"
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
exit $fail
