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
}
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
    # binary numbers (three or more 0/1 digits, not part of 100,000) are read digit by digit
    text = text.replace("_", " ")
    text = re.sub(r"(?<![\d.])(?<!\d,)[01]{3,}(?!\d)(?!,\d)",
                  lambda m: " ".join("one" if c == "1" else "zero" for c in m.group(0)), text)
    text = text.replace(" / ", " divided by ")
    text = text.replace("OR-ed", "or-ed")
    text = re.sub(r"\bx(\d+)\b", r"x \1", text)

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
