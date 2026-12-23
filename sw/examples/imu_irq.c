/* imu_irq.c - read the MPU6050 with interrupts; main is free while the I2C
 * works (step 13a-4) */
#include "csr.h"
#include "i2c.h"
#include "intc.h"
#include "runtime.h"

#define MPU 0x68u
#define PWR_MGMT_1 0x6Bu
#define ACCEL_XOUT_H 0x3Bu
#define N 14
#ifndef PERIOD_MS
#define PERIOD_MS 500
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

static void show(const char *name, int v) {
  print(name);
  print_int(v);
  print("\n");
}

int main(void) {
  if (wake() < 0) {
    print("no answer at 0x68\n");
    return 0;
  }
  write_csr(mtvec, (unsigned int)on_trap);
  INTC_ENABLE |= INTC_BIT(IRQ_I2C);
  set_csr(mie, MIE_MEIE);
  set_csr(mstatus, MSTATUS_MIE);

  while (1) {
    unsigned int loops = 0;
    unsigned int t0 = MTIME_LO;

    imu_start();
    while (busy)
      loops++; /* main's own work: here it only counts */

    show("az mg ", to16(buf[4], buf[5]) * 1000 / 16384);
    show("t cC ", to16(buf[6], buf[7]) * 100 / 340 + 3653);
    show("loops ", loops);
    print("\n");
    while (MTIME_LO - t0 < PERIOD_MS * (CLOCK_HZ / 1000))
      ;
  }
}
