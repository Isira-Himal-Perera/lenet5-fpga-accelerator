"""Check each retired activation and compare the complete records with V15."""
import csv
from pathlib import Path
import numpy as np
import model

reference = [model.infer(model.sample(i))[0] for i in range(10)]
for tensor, golden in zip([model.sample(0), *reference[0], model.infer(model.sample(0))[1]], model.golden(), strict=True):
    np.testing.assert_array_equal(tensor.ravel(), golden)

trace = iter(Path("layers.log").read_text().splitlines())
for name, count in [("inspect", 1), ("cross", 33), ("high", 33), ("replay", 33)]:
    filename = f"sim-{name}.csv"
    baseline = list(csv.DictReader((Path("../../v15-batch/de2") / filename).read_text().splitlines()))
    current = list(csv.DictReader(Path(filename).read_text().splitlines()))
    assert len(current) == len(baseline) == count
    for i, (old, new) in enumerate(zip(baseline, current)):
        for key in ["slot", "prediction", *map(str, range(10))]:
            assert old[key] == new[key], (name, i, key)
        assert next(trace) == "S " + new["slot"]
        conv1, pool1, conv2, pool2, fc1, fc2 = reference[i % 10]
        a, b, dense = bytearray(), bytearray(), []
        pooled = {"P": bytearray(), "Q": bytearray()}
        for line in trace:
            code, *data = line.split()
            if code == "A":
                a.extend(bytes.fromhex(data[0])[::-1])
            elif code == "B":
                assert int(data[0], 16) == len(b) % 16
                b.append(int(data[1], 16))
            elif code in pooled:
                pooled[code].extend(bytes.fromhex(data[0])[::-1])
            elif code in ("C", "D"):
                dense.append(bytes.fromhex(data[0])[::-1])
            else:
                assert code == "E" and data[0] == new["core_cycles"]
                break
        assert a == conv1.transpose(1, 2, 0).tobytes(), (name, i, "conv1")
        assert b == conv2.transpose(1, 2, 0).tobytes(), (name, i, "conv2")
        assert pooled["P"] == pool1.tobytes() and pooled["Q"] == pool2.tobytes()
        assert dense == [fc1.tobytes(), fc2.tobytes()], (name, i, "dense")
assert next(trace, None) is None
print("PASS Conv1, Pool1, Conv2, Pool2, FC1, FC2 and V15 scores on 100 records")
