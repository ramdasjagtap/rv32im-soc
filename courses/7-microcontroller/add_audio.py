#!/usr/bin/env python3
"""Add a spoken narration track to the lesson videos.

The narration text is taken from each video's .srt file (written by Manim from
the same say() calls that drive the animation), so the voice follows the
pictures.  Each subtitle line is spoken by the Kokoro text-to-speech model
(https://github.com/thewh1teagle/kokoro-onnx, Apache-2.0, runs offline) at the
moment the line appears.  A line that would run into the next one is spoken a
little faster (at most 1.3x).

    pip install kokoro-onnx soundfile
    # model files (~330 MB), once:
    #   https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/kokoro-v1.0.onnx
    #   https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/voices-v1.0.bin
    python add_audio.py --models DIR videos/*.mp4

The audio track of each video is replaced in place (running it twice is fine).
"""

import argparse
import os
import re
import subprocess
import sys
import tempfile

import numpy as np
import soundfile as sf

SR = 24000
MAX_SPEEDUP = 1.3

# ---------------------------------------------------------------------------
# pronunciation: turn CPU jargon into something a TTS voice reads correctly
# ---------------------------------------------------------------------------
WORDS = {
    "lw": "load word", "sw": "store word", "jalr": "jal-R", "lui": "L U I",
    "auipc": "A U I P C", "beq": "B E Q", "xor": "X-or", "nop": "no-op",
    "dmem": "D-mem", "mux3": "mux 3", "flopr": "flop-R", "ps": "picoseconds",
    "rd": "R D", "en": "E N", "YOUR": "your", "CPU": "C P U", "CPI": "C P I",
    "FPGA": "F P G A", "IF": "I F", "ID": "I D", "EX": "E X", "MEM": "mem",
    "WB": "W B", "ALU": "A L U", "PC": "P C", "funct3": "funct 3",
    # course 3: the M extension
    "mul": "mull", "mulh": "mull high", "mulhu": "mull high unsigned",
    "mulhsu": "mull high signed unsigned", "divu": "div unsigned", "remu": "rem unsigned",
    "RV32I": "R V 32 I", "RV32IM": "R V 32 I M", "DSP": "D S P", "DSP48": "D S P 48",
    "SRT": "S R T", "FDIV": "F div", "MARCH": "march", "MHz": "megahertz", "LUTs": "lookup tables",
    "FSM": "F S M", "FPUs": "F P Us", "GPUs": "G P Us", "ASIC": "A sick", "x86": "x 86",
    "PicoRV32": "Pico R V 32", "funct7": "funct 7", "IDLE": "idle", "BUSY": "busy", "DONE": "done",
    "regE_ctrl": "reg E control", "flopenrc": "flop E N R C", "floprc": "flop R C",
    "regE": "reg E", "regM": "reg M", "ctrl": "control", "MIN": "min", "UART": "U art", "SoC": "S O C",
    "AND": "and", "ANDs": "ands", "gcc": "G C C", "libgcc": "lib G C C", "sra": "S R A",
    "umodsi3": "U mod S I 3", "udivsi3": "U div S I 3", "mulsi3": "mull S I 3", "divsi3": "div S I 3",
    "modsi3": "mod S I 3", "rv32i": "R V 32 I", "rv32im": "R V 32 I M", "rs1": "R S 1", "rs2": "R S 2",
    # course 4: C on bare metal
    "imem": "I-mem", "crt0": "C R T zero", "bss": "B S S", "rodata": "read-only data",
    "andi": "and I", "bne": "B N E", "bgeu": "B G E U", "lbu": "L B U", "sb": "store byte",
    "sp": "S P", "ra": "R A", "a0": "A zero", "a5": "A five", "s0": "S zero", "s4": "S four",
    "s5": "S five", "t0": "T zero", "t1": "T one", "tx": "T X", "rx": "R X", "TX": "T X", "RX": "R X",
    "TXDATA": "T X data", "RXDATA": "R X data", "STATUS": "status", "EXIT": "exit",
    "CONSOLE": "console", "CYCLES": "cycles", "OS": "O S", "GTKWave": "G T K wave",
    "PYNQ": "pink", "CP2102": "C P 2 1 0 2", "USB": "U S B", "elf2hex": "elf to hex",
    "Vivado": "vi-vah-doh", "readmemh": "read mem H", "LSB": "L S B", "MSB": "M S B",
    "MMIO": "M M I O", "I/O": "I O", "RAM": "ram", "ROM": "rom", "UARTs": "U arts",
    "elf": "E L F", "nops": "no-ops", "uart": "U art",
}
# course 5: traps and interrupts
WORDS.update({
    "CSR": "C S R", "CSRs": "C S Rs", "Zicsr": "zee-icks-R", "zicsr": "zee-icks-R",
    "csrrw": "C S R R W", "csrrs": "C S R R S", "csrrc": "C S R R C", "csrrwi": "C S R R W I",
    "csrrsi": "C S R R S I", "csrrci": "C S R R C I", "csrr": "C S R read", "csrw": "C S R write",
    "csrs": "C S R set", "csrc": "C S R clear", "csrsi": "C S R set immediate",
    "csrci": "C S R clear immediate", "csrwi": "C S R write immediate",
    "mstatus": "M status", "mtvec": "M T vec", "mepc": "M E P C", "mcause": "M cause",
    "mtval": "M T val", "mie": "M I E", "mip": "M I P", "mscratch": "M scratch",
    "mcycle": "M cycle", "mcycleh": "M cycle high", "minstret": "M instret",
    "minstreth": "M instret high", "cycleh": "cycle high", "instret": "instret",
    "mtime": "M time", "mtimecmp": "M time compare", "mret": "M ret", "ecall": "E call",
    "ebreak": "E break", "wfi": "wait for interrupt", "WFI": "wait for interrupt",
    "rdcycle": "read cycle", "rdcycleh": "read cycle high", "mhartid": "M hart I D", "misa": "M I S A",
    "MIE": "M I E", "MPIE": "M P I E", "MPP": "M P P", "MTIE": "M T I E", "MEIE": "M E I E",
    "MTIP": "M T I P", "MEIP": "M E I P", "MSIE": "M S I E", "MSIP": "M S I P",
    "CLINT": "C lint", "PLIC": "P lick", "NVIC": "N vick", "ISR": "I S R", "DMA": "D M A",
    "ETH": "E T H", "irq": "I R Q", "IRQ": "I R Q", "irqs": "I R Qs", "ra": "R A", "sp": "S P",
    "TrapE": "trap E", "MretE": "M ret E", "MretGoE": "M ret go E", "CsrE": "C S R E", "CsrD": "C S R D",
    "EcallD": "E call D", "EcallE": "E call E", "IllegalD": "illegal D", "IllegalE": "illegal E",
    "EbreakD": "E break D", "EbreakE": "E break E", "MretD": "M ret D",
    "ValidD": "valid D", "ValidE": "valid E", "ValidM": "valid M", "ValidW": "valid W", "ValidF": "valid F",
    "Redirect": "redirect", "RedirectPC": "redirect P C", "PCE": "P C E", "PCD": "P C D", "PCF": "P C F",
    "DivE": "div E", "CsrRdataE": "C S R read data E", "BadCsrE": "bad C S R E",
    "irq_timer": "I R Q timer", "irq_ext": "I R Q external", "rx_valid": "R X valid",
    "tx_busy": "T X busy", "is_timer": "is timer", "maindec": "main deck", "trapdec": "trap deck",
    "csr": "C S R", "regE_ctrl": "reg E control", "regD": "reg D", "regM_ctrl": "reg M control",
    "RV32IM": "R V 32 I M", "rv32im_zicsr": "R V 32 I M zee-icks-R", "GCC": "G C C",
    "hazard": "hazard", "flopenrc": "flop E N R C", "StallF": "stall F", "StallD": "stall D",
    "FlushD": "flush D", "FlushE": "flush E", "FlushM": "flush M", "StallE": "stall E",
    "volatile": "volatile", "ns": "nanoseconds",
})

# course 6: the journey and the road ahead
WORDS.update({
    "OpenSBI": "open S B I", "SBI": "S B I", "Sv32": "S V 32", "MMU": "M M U", "TLB": "T L B",
    "RTOS": "R toss", "FreeRTOS": "free R toss", "Zephyr": "zephyr", "AMO": "A M O",
    "amoadd": "A M O add", "amoswap": "A M O swap", "LR": "L R", "SC": "S C", "hart": "hart",
    "harts": "harts", "hartid": "hart I D", "GPIO": "G P I O", "SPI": "S P I", "I2C": "I squared C",
    "PWM": "P W M", "JTAG": "J tag", "GDB": "G D B", "OpenOCD": "open O C D", "AXI": "A X I",
    "BRAM": "B ram", "DDR": "D D R", "DDR3": "D D R 3", "RISCOF": "risk off", "LiteX": "light X",
    "VexRiscv": "vex risk five", "PDK": "P D K", "PDKs": "P D Ks", "SKY130": "sky 130", "IHP": "I H P",
    "MCU": "M C U", "IoT": "I O T", "ISA": "I S A", "APB": "A P B", "WNS": "W N S", "CI": "C I",
    "MMCM": "M M C M", "CH340": "C H 3 4 0", "xv6": "x v 6", "PMP": "P M P", "ECC": "E C C",
    "MSI": "M S I", "IPI": "I P I", "Wishbone": "wishbone", "SymbiYosys": "symbi yosys",
    "Yosys": "yosys", "OpenROAD": "open road", "SG13G2": "S G 13 G 2", "Quartus": "quartus",
    "LUT": "lookup table", "PS": "P S", "PL": "P L", "ARM": "arm", "SD": "S D", "ML": "M L",
    "OS": "O S", "OSes": "O Ses", "bss": "B S S", "msip": "M S I P", "fence": "fence",
    "ROM": "rom", "MAC": "mack", "PLIC": "P lick", "CLINT": "C lint", "Zynq": "zink",
    "Zynq-7020": "zink 7020", "rv32": "R V 32", "A": "A",
})

# course 7: finish your microcontroller
WORDS.update({
    "INTC": "I N T C", "intc": "I N T C", "ADC": "A D C", "adc": "A D C", "XADC": "X A D C",
    "PWM": "P W M", "pwm": "P W M", "DRP": "D R P", "SAR": "S A R", "eoc": "E O C", "den": "D E N",
    "drdy": "data ready", "gnt": "grant", "req": "request", "IE": "I E", "ie": "I E", "INT": "int",
    "MPU6050": "M P U 60 50", "W25Q64": "W 25 Q 64", "LED": "L E D", "LEDs": "L E Ds", "RGB": "R G B",
    "STM32": "S T M 32", "ATmega328P": "A T mega 328 P", "STM32F103": "S T M 32 F 103", "NACK": "nack",
    "ACK": "ack", "DUTY": "duty", "PERIOD": "period", "CLAIM": "claim", "PENDING": "pending",
    "ENABLE": "enable", "KICK": "kick", "COUNT": "count", "START": "start", "STOP": "stop",
    "VAUX": "V aux", "GND": "ground", "WNS": "W N S", "kHz": "kilohertz", "Hz": "hertz",
    "InstrD": "instruction D", "ReadDataW": "read data W", "wdata": "W data", "rdata": "R data",
    "SDA": "S D A", "SCL": "S C L", "CS": "chip select", "imu": "I M U", "mpu": "M P U", "sel": "select",
    "we": "we", "AVR": "A V R", "AXI": "A X I", "MISO": "my-so", "MOSI": "mo-see", "mV": "millivolts",
    "OR": "or", "i2c": "I squared C", "soc": "S O C", "RAMs": "rams", "MemRead": "mem read", "busy_d": "busy D", "BRAM": "B ram", "BRAMs": "B rams", "CPI": "C P I",
})

PARTS = [
    ("MulDiv", "mul div "), ("ExResult", "E X result "), ("DivDone", "div done "),
    ("DivStart", "div start "), ("DivBusy", "div busy "), ("divStall", "div stall "),
    ("DivE", "div E "), ("MulRes", "mul result "), ("DivRes", "div result "),
    ("lwStall", "L W stall "), ("PCPlus4", "P C plus 4 "), ("PCSrc", "P C source "),
    ("PCTarget", "P C target "), ("PCNext", "P C next "), ("ALUResult", "A L U result "),
    ("ALUSrc", "A L U source "), ("ALUControl", "A L U control "), ("RegWrite", "reg write "),
    ("MemWrite", "mem write "), ("ResultSrc", "result source "), ("Result", "result "),
    ("WriteData", "write data "), ("ReadData", "read data "), ("Instr", "instruction "),
    ("Flush", "flush "), ("Stall", "stall "), ("Forward", "forward "), ("Fwd", "forward "),
    ("funct3", "funct 3 "), ("Jalr", "jal-R "), ("Zero", "zero "), ("SrcB", "source B "),
    ("SrcA", "source A "), ("RD1", "R D 1 "), ("RD2", "R D 2 "), ("Rs1", "R S 1 "),
    ("Rs2", "R S 2 "), ("Rd", "R D "), ("PC", "P C "), ("Branch", "branch "),
    ("Jump", "jump "), ("Load", "load "), ("ImmExt", "imm ext "),
]



def speak_token(tok):
    if tok in WORDS:
        return WORDS[tok]
    camel = any(c.isupper() for c in tok[1:]) or any(c.isdigit() for c in tok)
    if not camel:
        return tok
    out = tok
    for a, b in PARTS:
        out = out.replace(a, b)
    # left-over capital runs such as the stage letters (E, M, AE, BE) -> spelled
    out = re.sub(r"\b([A-Z]{2,3})\b", lambda m: " ".join(m.group(1)), out)
    return " ".join(out.split())


def normalise(text):
    text = text.replace("RISC-V's", "risk five's").replace("RISC-V", "risk five")
    text = text.replace("PYNQ-Z2", "pink Z 2").replace("Pmod", "P mod")
    text = text.replace("CLKS_PER_BIT", "clocks per bit").replace("8N1", "eight N one")
    # hex literals: 0x0001_4000 -> "hex one four zero zero zero" (leading zeros dropped)
    DIG = {"0": "zero", "1": "one", "2": "two", "3": "three", "4": "four", "5": "five", "6": "six",
           "7": "seven", "8": "eight", "9": "nine"}

    def hexword(m):
        h = m.group(1).replace("_", "").lstrip("0") or "0"
        return "hex " + " ".join(DIG.get(c, c.upper()) for c in h)
    text = re.sub(r"\b0x([0-9A-Fa-f_]+)\b", hexword, text)
    text = re.sub(r"\b(\d+) KB\b", r"\1 kilobytes", text)
    # binary numbers (three or more 0/1 digits, not part of 100,000) are read digit by digit
    # "87 us" is microseconds, but "let us" is not
    text = re.sub(r"(\d) us\b", r"\1 microseconds", text)
    text = text.replace("_", " ")
    text = re.sub(r"(?<![\d.])(?<!\d,)[01]{3,}(?!\d)(?!,\d)",
                  lambda m: " ".join("one" if c == "1" else "zero" for c in m.group(0)), text)
    text = text.replace("I/O", "I O")
    text = text.replace(" / ", " divided by ")
    text = text.replace("OR-ed", "or-ed")
    text = re.sub(r"\bx(\d+)\b", r"x \1", text)
    text = re.sub(r"\b([ast])(\d{1,2})\b", lambda m: m.group(1).upper() + " " + m.group(2), text)

    def slash(m):
        a, b = m.group(1), m.group(2)
        word = " and " if (any(c.islower() for c in a) or b in ("BE",)) else " slash "
        return a + word + b
    text = re.sub(r"([A-Za-z0-9]+)/([A-Za-z0-9]+)", slash, text)
    return re.sub(r"[A-Za-z][A-Za-z0-9]*(?:-[A-Za-z]+)?",
                  lambda m: speak_token(m.group(0)), text)


# ---------------------------------------------------------------------------
def read_srt(path):
    def ts(s):
        h, m, rest = s.split(":")
        sec, ms = rest.split(",")
        return int(h) * 3600 + int(m) * 60 + int(sec) + int(ms) / 1000
    blocks = open(path, encoding="utf-8").read().strip().split("\n\n")
    cues = []
    for b in blocks:
        lines = b.strip().split("\n")
        if len(lines) < 3:
            continue
        a, z = lines[1].split(" --> ")
        cues.append((ts(a.strip()), ts(z.strip()), " ".join(lines[2:])))
    return cues


def duration(video):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                        "-of", "csv=p=0", video], capture_output=True, text=True, check=True)
    return float(r.stdout.strip())


def narrate(video, tts, voice, base_speed):
    srt = os.path.splitext(video)[0] + ".srt"
    cues = read_srt(srt)
    total = duration(video)
    track = np.zeros(int((total + 1) * SR), dtype=np.float32)
    cursor, worst, faster = 0.0, 0.0, 0
    for i, (start, end, text) in enumerate(cues):
        nxt = cues[i + 1][0] if i + 1 < len(cues) else total
        room = max(nxt - start - 0.08, 0.5)
        say = normalise(text)
        audio, sr = tts.create(say, voice=voice, speed=base_speed, lang="en-us")
        length = len(audio) / sr
        if length > room:
            speed = min(MAX_SPEEDUP, base_speed * length / room)
            audio, sr = tts.create(say, voice=voice, speed=speed, lang="en-us")
            faster += 1
        assert sr == SR
        at = max(start, cursor)
        worst = max(worst, at - start)
        i0 = int(at * SR)
        if i0 + len(audio) > len(track):
            track = np.concatenate([track, np.zeros(i0 + len(audio) - len(track), np.float32)])
        track[i0:i0 + len(audio)] += audio
        cursor = at + len(audio) / SR + 0.05
    peak = float(np.max(np.abs(track))) or 1.0
    track = track / peak * 0.9
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "narration.wav")
        out = os.path.join(tmp, "out.mp4")
        sf.write(wav, track[: int(total * SR)], SR)
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", video, "-i", wav,
                        "-map", "0:v:0", "-map", "1:a:0", "-c:v", "copy", "-c:a", "aac",
                        "-b:a", "64k", "-ac", "1", "-af", "loudnorm=I=-16:TP=-1.5:LRA=11",
                        "-ar", "48000",
                        "-movflags", "+faststart", out], check=True)
        os.replace(out, video)
    print(f"{os.path.basename(video)}: {len(cues)} lines, {faster} spoken faster, "
          f"max lag {worst:.1f} s")


def short_espeak_path():
    """espeak-ng silently ignores a data path longer than ~160 characters (it then
    looks in the path it was built with and fails).  If the bundled data lives in
    such a deep folder (e.g. inside a virtualenv), use a copy in the temp folder."""
    import shutil
    try:
        import espeakng_loader
        from kokoro_onnx.config import EspeakConfig
    except ImportError:
        return None
    path = espeakng_loader.get_data_path()
    if len(path) < 150:
        return None
    short = os.path.join(tempfile.gettempdir(), "kokoro-espeak-ng-data")
    if not os.path.isdir(short):
        shutil.copytree(path, short)
    return EspeakConfig(data_path=short)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("videos", nargs="+")
    ap.add_argument("--models", default=os.environ.get("KOKORO_DIR", os.path.join(
        os.path.dirname(os.path.abspath(__file__)), ".kokoro")),
        help="folder with kokoro-v1.0.onnx and voices-v1.0.bin (or $KOKORO_DIR)")
    ap.add_argument("--voice", default="af_heart")
    ap.add_argument("--speed", type=float, default=1.0)
    ap.add_argument("--show-text", action="store_true",
                    help="only print what would be spoken, do not touch the videos")
    a = ap.parse_args()
    if a.show_text:
        for v in a.videos:
            for _, _, t in read_srt(os.path.splitext(v)[0] + ".srt"):
                print(normalise(t))
        return
    from kokoro_onnx import Kokoro
    tts = Kokoro(os.path.join(a.models, "kokoro-v1.0.onnx"), os.path.join(a.models, "voices-v1.0.bin"),
                 espeak_config=short_espeak_path())
    for v in a.videos:
        narrate(v, tts, a.voice, a.speed)


if __name__ == "__main__":
    sys.exit(main())
