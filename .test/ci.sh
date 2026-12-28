#!/usr/bin/env bash
# ci.sh - run every simulation test and fail if any of them failed.
#
#   .test/ci.sh test-mpu c    just these tests
#   .test/ci.sh            (GitHub Actions runs this on every push: .github/workflows/tests.yml)
#
# The testbenches print PASS/FAIL lines but always exit with code 0 (that is how $finish
# works), so each test is judged by its output: it must print "ALL PASS" (or, for the C
# programs, PASS for every program) and no FAIL line.
set -u
cd "$(dirname "$0")/.."
mkdir -p .test/out
TESTS="test test-riscv test-decoder test-muldiv test-divider test-uart-tx test-uart-rx test-uart
       test-m test-csr test-trap test-precise test-timer test-soc-timer test-irq test-irq-uart test-demo test-gpio test-soc-gpio test-rgb test-irq-gpio test-buttons test-spi test-spi-irq test-soc-spi test-flash test-flash-rw test-i2c-master test-i2c test-i2c-irq test-soc-i2c test-irq-bus test-intc test-irq-intc test-pwm test-soc-pwm test-fade test-tilt test-adc test-soc-adc test-fpga-adc test-knob test-dma-regs test-dma-tx test-dma-rx test-dmem-b test-memread test-soc-dma test-dma-print test-mpu test-imu test-imu-irq test-soc-uart test-imem-write test-boot test-fpga-top c"
[ $# -gt 0 ] && TESTS="$*"
bad=""
make programs > .test/out/ci_programs.log 2>&1 || { echo "FAIL  make programs"; cat .test/out/ci_programs.log; exit 1; }
for t in $TESTS; do
  log=.test/out/ci_$t.log
  make "$t" > "$log" 2>&1
  rc=$?
  if [ $rc -ne 0 ] || grep -a -q -E "^FAIL|FAILED|COMPILE ERROR|timeout" "$log" \
     || { [ "$t" != c ] && ! grep -a -q "ALL PASS" "$log"; }; then
    echo "FAIL  make $t"
    grep -a -E "FAIL|ERROR|rror" "$log" | head -15 | sed 's/^/      /'
    bad="$bad $t"
  else
    printf "PASS  make %-16s %s\n" "$t" "$(grep -a -E 'ALL PASS' "$log" | tail -1)"
  fi
done
echo
if [ -n "$bad" ]; then echo "FAILED:$bad"; exit 1; fi
echo "all tests passed"
