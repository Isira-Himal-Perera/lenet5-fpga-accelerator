from model import HERE, WEIGHTS, BIAS, SCALES, LAYERS

for name, w, lanes in zip(("fc1", "fc2", "fc3"), WEIGHTS[2:], (24, 12, 10)):
    with (HERE / "rom" / f"{name}.hex").open("w") as out:
        for first in range(0, len(w), lanes):
            for col in range(w.shape[1]):
                word = sum(
                    (int(w[row, col]) & 255) << (8 * (row - first))
                    for row in range(first, min(first + lanes, len(w)))
                )
                print(f"{word:0{lanes*2}x}", file=out)


for group in range(2):
    indices = slice(group * 8, (group + 1) * 8)
    for name, values, bits in [
        ("weights", WEIGHTS[1][indices], 8),
        ("bias", BIAS[1][indices], 32),
    ]:
        (HERE / "rom" / f"conv2_{group}_{name}.hex").write_text(
            "".join(f"{int(v)&((1<<bits)-1):0{bits//4}x}\n" for v in values.flat)
        )

(HERE / "rom/scales.svh").write_text(
    "".join(f"localparam integer M_{n.upper()}={m};\n" for n, m in zip(LAYERS, SCALES))
)

# Six filter rows and two unused zero words for the 3-bit address.
rows = WEIGHTS[0].reshape(6, 25)
words = [sum((int(x) & 255) << (8*i) for i,x in enumerate(row)) for row in rows]
(HERE / 'rom/conv1_rows.hex').write_text(''.join(f'{x:050x}\n' for x in words+[0,0]))

# Registered readback address decoder: pool bit, four bank bits, eight offset bits.
def map_word(i):
    if i >= 1576:
        return 0
    second = i >= 1176
    bank, offset = divmod(i-1176 if second else i, 25 if second else 196)
    return (int(second)<<12) | (bank<<8) | offset

(HERE/'rom/map_addr.bin').write_text(''.join(f'{map_word(i):013b}\n' for i in range(2048)))
bias1 = [int(v)&0xffffffff for v in BIAS[0].flat]
assert len(bias1)==6
(HERE/'rom/conv1_bias8.hex').write_text(''.join(f'{x:08x}\n' for x in bias1+[0,0]))
