"""Validate the simulated stream against the V16 integer reference."""
import struct
import sys

import model

def records():
    for line in sys.stdin:
        if line.startswith('ROW '):
            yield bytes.fromhex(line[4:])
        else:
            print(line.strip())


reference = [model.infer(model.sample(i))[1] for i in range(10)]
last = total = count = 0
for index, row in enumerate(records()):
    count += 1
    digit, *values = struct.unpack('<I10i5I', row)
    scores = values[:10]
    duration, ticks, ticket, received, busy = values[10:]
    expected = reference[index % 10]
    total += duration
    if (ticket != index or digit != expected.argmax() or scores != expected.tolist()
            or not 1 <= received-ticket <= 4 or ticks <= last or duration <= 0
            or total != busy or busy > ticks):
        raise ValueError(f'record {index} failed: {values}')
    last = ticks
    print(f'{index:02} digit={digit} cycles={duration} occupancy={received-ticket} '
          f'average={(index+1)*50_000_000/ticks:.1f} frames/s busy={busy/ticks:.1%}')
if count != 40:
    raise ValueError(f'expected 40 records, received {count}')
print('PASS 40 predictions and 400 scores')
