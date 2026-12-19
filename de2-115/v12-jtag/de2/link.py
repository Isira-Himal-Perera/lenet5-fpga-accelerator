"""DE2-115 wire protocol, one in-flight request per serial connection."""

import struct
from time import perf_counter


def encode_image(pixels, compact=True):
    if len(pixels) != 1024:
        raise ValueError("Expected 32 × 32 grayscale pixels")
    raw = b"IM" + pixels
    if not compact:
        return raw
    packet = bytearray(b"IZ")
    i = 0
    while i < len(pixels):
        value = pixels[i]
        packet.append(value)
        i += 1
        if value == 0:
            begin = i
            while i < len(pixels) and pixels[i] == 0 and i - begin < 255:
                i += 1
            packet.append(i - begin)
    return bytes(packet) if len(packet) < len(raw) else raw


def classify(port, pixels, compact=True):
    packet = encode_image(pixels, compact)
    start = perf_counter()
    port.write(packet)
    raw = port.read(47)
    elapsed = perf_counter() - start
    if len(raw) != 47 or raw[:2] != b"LN":
        raise IOError("Incomplete FPGA response. Press KEY0 and retry.")
    digit, cycles, *logits = struct.unpack("<BI10i", raw[2:])
    if not cycles or digit != max(range(10), key=logits.__getitem__):
        raise IOError("Invalid FPGA prediction or cycle count")
    return digit, cycles, logits, elapsed


def read_maps(port):
    start = perf_counter()
    port.write(b"F")
    data = port.read(1576)
    if len(data) != 1576:
        raise IOError("Incomplete feature-map response. Press KEY0 and retry.")
    return data, perf_counter() - start
