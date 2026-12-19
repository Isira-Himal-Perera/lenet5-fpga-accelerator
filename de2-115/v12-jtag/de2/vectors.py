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

from link import encode_image
import random
frames = [encode_image(sample(i).tobytes()) for i in range(10)]
print("UART request bytes", list(map(len, frames)))
frame = frames[0]
assert frame.startswith(b'IZ')
blob = len(frame).to_bytes(2, "little") + frame
(out/"compact.hex").write_text("".join(f"{x:02x}\n" for x in blob.ljust(1028,b'\0')))
rng = random.Random(12)
for pixels in [bytes(1024),bytes([255])*1024,bytes([0,1])*512]+[
        bytes(n)+bytes([1])*(1024-n) for n in (1,255,256,257,512,1023)]+[
        bytes(rng.choice([0,0,0,rng.randrange(256)]) for _ in range(1024)) for _ in range(100)]:
    packet=encode_image(pixels)
    assert len(packet)<=1026
    stream=iter(packet[2:])
    result=packet[2:] if packet[:2]==b'IM' else b''.join(bytes([v]) if v else bytes(next(stream)+1) for v in stream)
    assert result==pixels
print("PASS 109 lossless packet round trips")
