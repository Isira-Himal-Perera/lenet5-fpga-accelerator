from model import HERE, infer, sample

out = HERE / "vectors"
out.mkdir(exist_ok=True)
for i in range(10):
    trace, scores = infer(sample(i))
    maps = list(trace[1].flat) + list(trace[3].flat)
    (out / f"maps{i}.hex").write_text("".join(f"{int(v):02x}\n" for v in maps))
    (out / f"scores{i}.hex").write_text(
        "".join(f"{int(v)&0xffffffff:08x}\n" for v in scores)
    )
