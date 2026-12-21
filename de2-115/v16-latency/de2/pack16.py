"""Pack little-endian parallel coefficient rows from unchanged quantized weights."""
from pathlib import Path
from model import WEIGHTS

def pack(name, rows):
    Path("rom",name+".hex").write_text("".join(
        row.astype("uint8")[::-1].tobytes().hex()+"\n" for row in rows))

pack("conv2_rows", WEIGHTS[1].reshape(16,150))
pack("fc2", WEIGHTS[3].reshape(2,42,120).transpose(0,2,1).reshape(240,42))
