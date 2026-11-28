#!/usr/bin/env bash
# Render the lessons of course 5 (Traps and interrupts on your RISC-V CPU, t1..t8), and collect the
# finished videos, subtitles and scripts.
#
# The lessons read the real compiler output and measured runs kept in data/ (see
# data/measurements.md), so nothing has to be built first.
#
#   ./render.sh              1080p, 30 fps (final quality), every lesson
#   ./render.sh preview      480p, 15 fps  (fast, for checking changes)
#   ./render.sh h t3 t6      only these lessons (any quality)
#
# Output:  videos/<lesson>.mp4 + videos/<lesson>.srt,  scripts/<lesson>.md
#
# If kokoro-onnx is installed (see add_audio.py), the spoken narration is added
# to each new video. Set TTS_PYTHON to the python that has it (default: python3)
# and KOKORO_DIR to the folder with the model files (default: .kokoro).
set -euo pipefail
cd "$(dirname "$0")"

LESSONS=(
  "t1_where_we_are.py           T1_WhereWeAre           t1_where_we_are"
  "t2_polling_vs_interrupts.py  T2_PollingVsInterrupts  t2_polling_vs_interrupts"
  "t3_zicsr.py                  T3_Zicsr                t3_zicsr"
  "t4_machine_mode.py           T4_MachineMode          t4_machine_mode"
  "t5_handlers_in_c.py          T5_HandlersInC          t5_handlers_in_c"
  "t6_precise_traps.py          T6_PreciseTraps         t6_precise_traps"
  "t7_hardware_plan.py          T7_HardwarePlan         t7_hardware_plan"
  "t8_testing_steps.py          T8_TestingSteps         t8_testing_steps"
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
