from pathlib import Path
import struct
import model

def verify(data,n,wide,samples=None):
    fmt=struct.Struct('<I10i5I' if wide else '<4I')
    if len(data)!=fmt.size*n:
        raise ValueError('record length')
    refs=[model.infer(samples[i] if samples is not None else model.sample(i))[1] for i in range(min(n,10))]
    for i,row in enumerate(fmt.iter_unpack(data)):
        expected=refs[i%10]
        duration,ticks,ticket=row[11:14] if wide else row[1:]
        if ticket!=i or duration!=3442 or row[0]!=expected.argmax() or (wide and list(row[1:11])!=expected.tolist()):
            raise ValueError((i,row))
    print('PASS',n,'frames, last retirement tick (mod 2^32)',ticks)

if __name__=='__main__':
    lines=Path('capture').read_text().splitlines()
    rows=[bytes.fromhex(x[4:]) for x in lines if x.startswith('ROW ')]
    for x in lines:
        if not x.startswith(('ROW ','-')): print(x)
    for n,w in [(1,1),(1,1),(40,1),(40,1),(40,0),(40,1),(40,1),(1,1)]:
        verify(b''.join(rows[:n]),n,w)
        del rows[:n]
    if rows: raise ValueError('extra rows')
    print('PASS 203 predictions and 1630 scores')
