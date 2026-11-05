# hi.S - the CPU talks through YOUR uart (step 8c: the uart inside the soc)
#
# It prints "Hi\n" on the uart, then receives 3 lowercase letters from the PC
# and sends each one back in uppercase. The testbench (.test/tb_soc_uart.v)
# plays the PC on the uart_tx / uart_rx pins.
#
# Both directions use polling, exactly like the C runtime will:
#   putc: wait until STATUS.tx_busy = 0, then store the byte to TXDATA
#   getc: wait until STATUS.rx_valid = 1, load RXDATA, then store 2 to STATUS (clear)

        .equ UART, 0x10001000           # TXDATA +0, STATUS +4, RXDATA +8   (your uart.v)
        .equ IO,   0x10000000           # CONSOLE +0, EXIT +4               (the testbench)

        .text
        .globl _start
_start:
        li   s0, UART
        li   s1, IO

        li   a0, 'H'
        jal  ra, putc
        li   a0, 'i'
        jal  ra, putc
        li   a0, '\n'
        jal  ra, putc

        li   s2, 3                      # echo 3 letters
echo:
        jal  ra, getc
        addi a0, a0, -32                # 'a' -> 'A'
        jal  ra, putc
        addi s2, s2, -1
        bnez s2, echo

waittx:                                 # let the last byte leave the pin
        lw   t0, 4(s0)
        andi t0, t0, 1
        bnez t0, waittx
        sw   zero, 4(s1)                # EXIT, exit code 0
done:
        j    done

putc:                                   # send a0
        lw   t0, 4(s0)                  # STATUS
        andi t0, t0, 1                  # tx_busy
        bnez t0, putc
        sw   a0, 0(s0)                  # TXDATA
        ret

getc:                                   # receive into a0
        lw   t0, 4(s0)                  # STATUS
        andi t0, t0, 2                  # rx_valid
        beqz t0, getc
        lw   a0, 8(s0)                  # RXDATA
        li   t0, 2
        sw   t0, 4(s0)                  # write 1 to bit 1: clear rx_valid
        ret
