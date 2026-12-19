"""One Quartus STP session per image. Optional map reads share that session."""
import os, re, struct, subprocess, tempfile, time
from pathlib import Path

def classify_jtag(data, maps=False):
    if len(data)!=1024:
        raise ValueError("Expected 1024 pixels")
    words, reads = [], []
    def queue(payload=b'', count=0):
        seq=len(words)+1
        control=(128+count) if count else len(payload)
        word=bytes([seq,control])+payload.ljust(30,b'\0')
        words.append(''.join(format(b,'08b') for b in word))
        if count:
            reads.append((seq,count))
    def receive(n):
        for i in range(0,n,30):
            queue(count=min(30,n-i))
    frame=b'IM'+data
    for i in range(0,len(frame),30):
        queue(frame[i:i+30])
    receive(47)
    if maps:
        queue(b'F')
        receive(1576)
    with tempfile.TemporaryDirectory() as tmp:
        path=Path(tmp)/'commands.txt'
        path.write_text('\n'.join(words)+'\n')
        start=time.perf_counter()
        proc=subprocess.run(['quartus_stp','-t',str(Path(__file__).with_name('transfer.tcl').resolve())],
            env=dict(os.environ,LN_COMMANDS=str(path)),stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,text=True,timeout=90)
        elapsed=time.perf_counter()-start
    replies=re.findall(r'LN_REPLY=([01]{256})',proc.stdout)
    if proc.returncode or 'LN_DONE' not in proc.stdout or len(replies)!=len(reads):
        raise IOError('JTAG failed. Check USB-Blaster and V12 SOF. '+proc.stdout[-550:])
    raw=bytearray()
    for bits,(seq,n) in zip(replies,reads):
        word=int(bits,2).to_bytes(32,'big')
        if word[:2]!=bytes([165,seq]):
            raise IOError("JTAG sequence mismatch")
        raw.extend(word[-n:])
    digit,cycles,*scores=struct.unpack('<BI10i',raw[2:47])
    if raw[:2]!=b'LN' or cycles<2 or digit!=max(range(10),key=scores.__getitem__):
        raise IOError("Invalid classification packet")
    return digit,cycles,scores,elapsed,bytes(raw[47:]) if maps else None

if __name__=='__main__':
    from model import sample,infer
    for i in range(10):
        x=sample(i)
        trace,y=infer(x)
        digit,cycles,scores,t,m=classify_jtag(x.tobytes(),True)
        if scores!=y.tolist() or m!=trace[1].tobytes()+trace[3].tobytes() or cycles!=3442:
            raise SystemExit(f'FAIL sample {i}, digit {digit}, bridge clocks {cycles}')
        print(f'PASS sample {i}, digit {digit}, {cycles-1} core clocks, STP including startup and maps {t*1000:.1f} ms')
