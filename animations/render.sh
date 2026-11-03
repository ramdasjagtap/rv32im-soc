#!/usr/bin/env bash
# Render the lessons of course 2 (Running C on your RISC-V CPU, c1..c6) and
# course 3 (The M extension on your pipelined CPU, m1..m8), and collect the
# finished videos, subtitles and scripts.
#
# The lessons show real compiler output and real runs: build them first with
#   sw/build.sh && MARCH=rv32im sw/build.sh && .test/run_c.sh   (repository root)
#
#   ./render.sh              1080p, 30 fps (final quality), every lesson
#   ./render.sh preview      480p, 15 fps  (fast, for checking changes)
#   ./render.sh h m          only course 3;  ./render.sh h c  only course 2
#   ./render.sh h m3 c2      only these lessons (any quality)
#
# Output:  videos/<lesson>.mp4 + videos/<lesson>.srt,  scripts/<lesson>.md
#
# If kokoro-onnx is installed (see add_audio.py), the spoken narration is added
# to each new video. Set TTS_PYTHON to the python that has it (default: python3)
# and KOKORO_DIR to the folder with the model files (default: .kokoro).
set -euo pipefail
cd "$(dirname "$0")"

LESSONS=(
  "c1_big_picture.py     C1_BigPicture      c1_big_picture"
  "c2_compiler.py        C2_Compiler        c2_compiler"
  "c3_memory.py          C3_Memory          c3_memory"
  "c4_startup_io.py      C4_StartupIO       c4_startup_io"
  "c5_sum_example.py     C5_SumExample      c5_sum_example"
  "c6_bigger_programs.py C6_BiggerPrograms  c6_bigger_programs"
  "m1_what_is_m.py             M1_WhatIsM              m1_what_is_m"
  "m2_binary_multiply.py       M2_BinaryMultiply       m2_binary_multiply"
  "m3_simple_multipliers.py    M3_SimpleMultipliers    m3_simple_multipliers"
  "m4_fast_multipliers.py      M4_FastMultipliers      m4_fast_multipliers"
  "m5_binary_divide.py         M5_BinaryDivide         m5_binary_divide"
  "m6_dividers.py              M6_Dividers             m6_dividers"
  "m7_pipeline_integration.py  M7_PipelineIntegration  m7_pipeline_integration"
  "m8_verilog_testing.py       M8_VerilogTesting       m8_verilog_testing"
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
