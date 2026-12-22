
#include "i2c.h"
#include "runtime.h"

#define MPU 0x68u
#define PWR_MGMT_1 0x6Bu

static unsigned int i2c_send(unsigned int b) {
  I2C_DATA = b;
  return i2c_cmd(I2C_WRITE);
}

static int read_reg(unsigned int reg) {
  int value;
  i2c_cmd(I2C_START);
  if (i2c_send(MPU << 1)) {
    i2c_cmd(I2C_STOP);
    return -1;
  }
  i2c_send(reg);
  i2c_cmd(I2C_START);
  i2c_send(MPU << 1 | 1);
  i2c_cmd(I2C_READ);
  value = I2C_DATA;
  i2c_cmd(I2C_STOP);
  return value;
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
  print("before: ");
  print_hex(read_reg(PWR_MGMT_1));

  if (write_reg(PWR_MGMT_1, 0x00u) < 0) {
    print("\nno answer at 0x68\n");
    return 0;
  }

  print("\nafter:  ");
  print_hex(read_reg(PWR_MGMT_1));
  print("\n");
  return 0;
}
