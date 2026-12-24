/* tilt.c - tilt the MPU6050 and LD4 follows: I2C, interrupts and PWM together
 * (step 14a-4) */
#include "csr.h"
#include "i2c.h"
#include "intc.h"
#include "pwm.h"
#include "runtime.h"

#define MPU 0x68u
#define PWR_MGMT_1 0x6Bu
#define ACCEL_XOUT_H 0x3Bu
#define N 14
#ifndef PERIOD_MS
#define PERIOD_MS 10 /* 100 readings per second */
#endif

/* shared by main and the handler */
static volatile unsigned int
    step; /* which command of the conversation has just run */
static volatile unsigned int n; /* how many bytes are in buf */
static volatile unsigned int
    busy; /* 1 = a reading is running, buf belongs to the handler */
static volatile unsigned char buf[N];

/* start a WRITE and return at once: the handler is called when it has ended */
static void send(unsigned int b) {
  I2C_DATA = b;
  I2C_CMD = I2C_WRITE;
}

/* main calls this, and goes on with its own work */
static void imu_start(void) {
  step = 0;
  n = 0;
  busy = 1;
  I2C_IRQ = I2C_IE | I2C_DONE; /* interrupt on, and forget an old DONE */
  I2C_CMD = I2C_START;         /* the first command of the conversation */
}

/* the handler calls this each time a command has ended: start the next one */
static void i2c_step(void) {
  I2C_IRQ = I2C_DONE | I2C_IE; /* clear DONE, keep IE */
  switch (step++) {
  case 0: /* START is over */
    send(MPU << 1);
    break;
  case 1: /* the address is over */
    send(ACCEL_XOUT_H);
    break;
  case 2: /* the register number is over */
    I2C_CMD = I2C_START;
    break;
  case 3: /* the second START is over */
    send((MPU << 1) | 1);
    break;
  case 4: /* the read address is over: ask for the first byte */
    I2C_CMD = I2C_READ | I2C_ACK;
    break;
  case 5: /* a byte has arrived */
    buf[n++] = I2C_DATA;
    if (n < N) {
      I2C_CMD = (n < N - 1) ? (I2C_READ | I2C_ACK) : I2C_READ;
      step = 5; /* come back here for the next byte */
    } else {
      I2C_CMD = I2C_STOP;
    }
    break;
  case 6: /* STOP is over */
    I2C_IRQ = 0;
    busy = 0;
    break;
  }
}

void __attribute__((interrupt("machine"))) on_trap(void) {
  unsigned int id;
  if (read_csr(mcause) != MCAUSE_EXT)
    return;
  while ((id = INTC_CLAIM) != 0) {
    switch (id) {
    case IRQ_I2C:
      i2c_step();
      break;
    default:
      INTC_ENABLE &= ~INTC_BIT(id);
      break;
    }
  }
}

/* wake up the sensor. Only once and before the interrupts are on, so polling is
 * fine */
static int wake(void) {
  static const unsigned char msg[3] = {MPU << 1, PWR_MGMT_1, 0x00};
  unsigned int nack = 0;
  i2c_cmd(I2C_START);
  for (int i = 0; i < 3; i++) {
    I2C_DATA = msg[i];
    nack |= i2c_cmd(I2C_WRITE);
  }
  i2c_cmd(I2C_STOP);
  return nack ? -1 : 0;
}

static int to16(unsigned char hi, unsigned char lo) {
  return (short)((hi << 8) | lo);
}

/* bright = level * level: 0 = dark, 224 or more = always on (PERIOD is 50000)
 */
static void light(unsigned int ch, int level) { PWM_DUTY(ch) = level * level; }

int main(void) {
  if (wake() < 0) {
    print("no answer at 0x68\n");
    return 0;
  }
  print("tilt me\n");
  write_csr(mtvec, (unsigned int)on_trap);
  INTC_ENABLE |= INTC_BIT(IRQ_I2C);
  set_csr(mie, MIE_MEIE);
  set_csr(mstatus, MSTATUS_MIE);

  light(PWM_RED, 0);
  light(PWM_BLUE, 0);
  PWM_ENABLE =
      (1u << PWM_RED) | (1u << PWM_BLUE); /* two channels on: red and blue */

  while (1) {
    unsigned int t0 = MTIME_LO;

    imu_start();
    while (busy)
      ; /* main is free here */

    int ax = to16(buf[0], buf[1]); /* -16384 .. 16384 = -1 g .. 1 g */
    int level = ax / 64;           /* -256 .. 256 */

    if (level >= 0) { /* tilted one way: red */
      light(PWM_RED, level);
      light(PWM_BLUE, 0);
    } else { /* the other way: blue */
      light(PWM_RED, 0);
      light(PWM_BLUE, 0 - level); /* a level is never negative */
    }
    while (MTIME_LO - t0 < PERIOD_MS * (CLOCK_HZ / 1000))
      ;
  }
}
