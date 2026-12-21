"""Validate packed weights and evaluate the shared integer model on MNIST."""
import argparse
from pathlib import Path
import numpy as np
import model

def unpack(name):
    return np.array([np.frombuffer(bytes.fromhex(line), dtype=np.int8)[::-1]
                     for line in Path("rom", name+".hex").read_text().splitlines()])

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("data", type=Path, nargs="?", default=Path("../../../sw/data/MNIST/raw"))
    args = ap.parse_args()
    for path in model.EXPORT.glob("*"):
        assert path.read_bytes() == (Path("../../v15-batch/sw/export") / path.name).read_bytes()
    packed = [
        unpack("conv1_rows")[:6],
        unpack("conv2_rows"),
        unpack("fc1").reshape(25,16,2,60).transpose(2,3,1,0),
        unpack("fc2").reshape(2,120,42).transpose(0,2,1),
        unpack("fc3").T,
    ]
    for actual, ref in zip(packed, model.WEIGHTS, strict=True):
        np.testing.assert_array_equal(actual.reshape(ref.shape), ref)
    print("PASS packed weights and unchanged V15 exports")
    images = np.fromfile(args.data/"t10k-images-idx3-ubyte", dtype="u1", offset=16).reshape(10000,28,28)
    labels = np.fromfile(args.data/"t10k-labels-idx1-ubyte", dtype="u1", offset=8)
    assert labels.shape == (10000,) and labels.max() < 10
    n = 0
    with open("vectors.log","w") as out:
        for i,(im,label) in enumerate(zip(images,labels)):
            x = np.pad(im, 2)
            scores = model.infer(x)[1]
            n += int(scores.argmax()==label)
            if i % 100 == 0:
                print(x.tobytes()[::-1].hex(), scores.astype("<i4").tobytes()[::-1].hex(), int(label), file=out)
        print("MNIST reference", n, "/ 10000")
        for x in [np.zeros((32,32),"u1"), np.full((32,32),255,"u1"),
                  np.tile(np.array([255,0],"u1"),(32,16)),
                  *np.random.default_rng(16).integers(0,256,(13,32,32),dtype="u1")]:
            scores = model.infer(x)[1]
            print(x.tobytes()[::-1].hex(), scores.astype("<i4").tobytes()[::-1].hex(), -1, file=out)

if __name__ == "__main__":
    main()
