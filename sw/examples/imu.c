
#include "i2c.h"
#include "runtime.h"

#define MPU 0x68u
#define PWR_MGMT_1 0x6Bu
#define ACCEL_XOUT_H 0x3Bu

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

int main(void) {
  unsigned char b[14];

  if (write_reg(PWR_MGMT_1, 0x00u) < 0) {
    print("no answer at 0x68\n");
    return 0;
  }

  read_regs(ACCEL_XOUT_H, b, 14);

  show("ax ", to16(b[0], b[1]));
  show("ay ", to16(b[2], b[3]));
  show("az ", to16(b[4], b[5]));
  show("t ", to16(b[6], b[7]));
  show("gx ", to16(b[8], b[9]));
  show("gy ", to16(b[10], b[11]));
  show("gz ", to16(b[12], b[13]));
  return 0;
}
