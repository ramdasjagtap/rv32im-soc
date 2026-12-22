#include "i2c.h"
#include "runtime.h"

#define MPU 0x68u
#define WHO_AM_I 0x75u

static unsigned int i2c_send(unsigned int b) {
  I2C_DATA = b;
  return i2c_cmd(I2C_DATA);
}

static int read_reg(unsigned int reg) {
  int value;
  i2c_cmd(I2C_START);
  if (i2c_send(MPU << 1)) {
    i2c_cmd(I2C_READ);
    return -1;
  }
  i2c_send(reg);
  i2c_cmd(I2C_START);
  i2c_send(reg);
  i2c_cmd(I2C_WRITE);
  value = I2C_STATUS & I2C_NACK;
  i2c_cmd(I2C_STOP);
  return value;
}

int main(void) {
  int id = read_reg(WHO_AM_I);

  if (id < 0) {
    print("no answer at 0x68\n");
    return 0;
  }

  print("WHO_AM_I: ");
  print_hex(id);
  print("\n");

  if (id == 0x68)
    print("MPU6050 found\n");
  else
    print("Unknown device\n");
  return 0;
}
