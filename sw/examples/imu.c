
#include "csr.h"
#include "i2c.h"
#include "runtime.h"

#define MPU 0x68u
#define PWR_MGMT_1 0x6Bu
#define ACCEL_XOUT_H 0x3Bu
#ifndef PERIOD_MS
#define PERIOD_MS 500
#endif

static unsigned int i2c_send(unsigned int b) {
  I2C_DATA = b;
  return i2c_cmd(I2C_WRITE);
}

static int read_regs(unsigned int reg, unsigned char *buf, int n) {
  i2c_cmd(I2C_START);
  if (i2c_send(MPU << 1)) {
    i2c_cmd(I2C_STOP);
    return -1;
  }
  i2c_send(reg);
  i2c_cmd(I2C_START);
  i2c_send(MPU << 1 | 1);
  for (int i = 0; i < n; i++) {
    if (i < n - 1)
      i2c_cmd(I2C_READ | I2C_ACK);
    else
      i2c_cmd(I2C_READ);
    buf[i] = I2C_DATA;
  }
  i2c_cmd(I2C_STOP);
  return 0;
}

static int to16(unsigned char hi, unsigned char lo) {
  return (short)((hi << 8) | lo);
}

static void show(const char *name, int v) {
  print(name);
  print_int(v);
  print("\n");
}

static int write_reg(unsigned int reg, unsigned int value) {
  i2c_cmd(I2C_START);
  if (i2c_send(MPU << 1)) {
    i2c_cmd(I2C_STOP);
    return -1;
  }
  i2c_send(reg);
  i2c_send(value);
  i2c_cmd(I2C_STOP);
  return 0;
}

static void wait_ms(unsigned int ms) {
  unsigned int start = MTIME_LO;
  while (MTIME_LO - start < ms * (CLOCK_HZ / 1000))
    ;
}

static const char *const name[7] = {"ax mg ",   "ay mg ",   "az mg ",  "t cC ",
                                    "gx mdps ", "gy mdps ", "gz mdps "};

int main(void) {
  unsigned char b[14];

  if (write_reg(PWR_MGMT_1, 0x00u) < 0) {
    print("no answer at 0x68\n");
    return 0;
  }

  while (1) {
    read_regs(ACCEL_XOUT_H, b, 14);
    for (int i = 0; i < 7; i++) {
      int v = to16(b[(i * 2)], b[(i * 2) + 1]);
      if (i < 3)
        v = v * 1000 / 16384;
      else if (i == 3)
        v = v * 100 / 340 + 3653;
      else
        v = v * 1000 / 131;

      show(name[i], v);
    }
    print("\n");
    wait_ms(PERIOD_MS);
  }
}
