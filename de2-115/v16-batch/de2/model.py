"""Integer LeNet-5 reference and ROM packing for the checked-in model."""

import json
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
EXPORT = HERE.parent / "sw/export"
LAYERS = ("conv1", "conv2", "fc1", "fc2", "fc3")
SHAPES = ((6, 1, 5, 5), (16, 6, 5, 5), (120, 400), (84, 120), (10, 84))


def load(name, signed_bits=0):
    a = np.array(
        [int(v, 16) for v in (EXPORT / (name + ".hex")).read_text().split()],
        dtype=np.int64,
    )
    if signed_bits:
        sign = 1 << (signed_bits - 1)
        a = (a ^ sign) - sign
    return a


WEIGHTS = [load(n + "_weights", 8).reshape(s) for n, s in zip(LAYERS, SHAPES)]
BIAS = [load(n + "_bias", 32) for n in LAYERS]


def sample(i):
    return load(f"input_img_{i}").reshape(32, 32).astype(np.uint8)


def accum(i, x):
    if i < 2:
        windows = np.lib.stride_tricks.sliding_window_view(x, (5, 5), axis=(1, 2))
        return (
            np.einsum("ocij,chwij->ohw", WEIGHTS[i], windows) + BIAS[i][:, None, None]
        )
    return WEIGHTS[i] @ x.ravel() + BIAS[i]


def pool(x):
    c, h, w = x.shape
    return x.reshape(c, h // 2, 2, w // 2, 2).max(axis=(2, 4))


def golden():
    return [
        np.fromstring(block.splitlines()[1], sep=" ", dtype=np.int64)
        for block in (EXPORT / "golden_img_0.txt").read_text().strip().split("\n\n")
    ]


# Q0.32 values consistent with all committed golden tensors and scores.
_ratios = json.loads((EXPORT / "requant.json").read_text())["q32"]
SCALES = tuple(np.array(_ratios[n],dtype=np.int64)[:,None,None] if isinstance(_ratios[n],list) else _ratios[n] for n in LAYERS[:-1])


def infer(image):
    x = image.reshape(1, 32, 32)
    trace = []
    for i in range(5):
        a = accum(i, x)
        if i == 4:
            return trace, a
        v = np.maximum(a, 0) * SCALES[i]
        q = v >> 32
        r = v & 0xFFFFFFFF
        x = np.minimum(
            255, q + ((r > 0x80000000) | ((r == 0x80000000) & ((q & 1) == 1)))
        ).astype(np.uint8)
        trace.append(x)
        if i < 2:
            x = pool(x)
            trace.append(x)
    return trace, a


if __name__ == "__main__":
    import ast

    print("Q32 multipliers", SCALES)
    for i, line in enumerate((EXPORT / "samples.txt").read_text().splitlines()):
        trace, s = infer(sample(i))
        ref = ast.literal_eval(line.split("logits=")[1])
        np.testing.assert_array_equal(s, ref)
        print(i, int(s.argmax()), "max absolute score delta", max(abs(s - ref)))
    print(
        "golden activation mismatches",
        [
            np.count_nonzero(a.ravel() != b)
            for a, b in zip(infer(sample(0))[0], golden()[1:])
        ],
    )

    for actual, expected in zip(infer(sample(0))[0], golden()[1:]):
        np.testing.assert_array_equal(actual.ravel(), expected)
