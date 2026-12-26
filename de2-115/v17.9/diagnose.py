"""V17.9 only. Replaces external images. Run after KEY0 reset."""
from pathlib import Path
import argparse,os,struct,subprocess,sys,hashlib,time
root=Path(__file__).resolve().parent
sys.path.insert(0,str(root.parent/'v16/de2'))
from verify import verify
import model

def patterns():
    yield 'sample0',model.sample(0).tobytes()
    for x in [0,0xffffffff,0xaaaaaaaa,0x55555555]+[1<<i for i in range(32)]:
        yield f'{x:08x}',struct.pack('<I',x)*256
    yield 'address',b''.join(struct.pack('<I',i*0x913745ab & 0xffffffff) for i in range(256))

def inspect(name,expected,raw,prior):
    if len(raw)!=1024: raise ValueError(f'{name} received {len(raw)} bytes')
    diff=[i for i,(x,y) in enumerate(zip(expected,raw)) if x!=y]
    print(name,'sha256',hashlib.sha256(raw).hexdigest(),'mismatched bytes',len(diff),
          'changed since previous',None if prior is None else raw!=prior,flush=True)
    if diff:
        i=diff[0]
        print(f'first byte {i}, expected {expected[i]:02x}, actual {raw[i]:02x}, '
              f'bank {i//16%4}, burst {i//16}, beat {i//4%4}, lane {i%4}')
    return bool(diff)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--patterns',action='store_true')
    parser.add_argument('--reads',type=int,default=3)
    args=parser.parse_args()
    if args.reads<1: parser.error('positive reads required')
    out=root/'project'/time.strftime('diag-%Y%m%d-%H%M%S')
    out.mkdir(parents=True)
    print('Raw captures',out)
    def call(flag,name):
        dst=out/name
        subprocess.run(['quartus_stp','-t',str(root/'transfer.tcl')],check=True,
          env=dict(os.environ,LN_COMMANDS=str(src),LN_OUT=str(dst),LN_FLAGS=str(flag)))
        return dst.read_bytes()
    failed=False
    for name,data in patterns():
        src=out/(name+'.input')
        src.write_bytes(data)
        direct=call(4,name+'.direct')
        failed |= inspect(name+' direct',data,direct,None)
        last=None
        for j in range(args.reads):
            raw=call(132,f'{name}.reload{j}')
            failed |= inspect(f'{name} reload {j}',data,raw,last)
            print('direct vs reload differences',sum(x!=y for x,y in zip(raw,direct)))
            last=raw
        if name=='sample0':
            for flag,label in [(168,'bypass'),(160,'archive')]:
                for j in range(args.reads):
                    try: verify(call(flag,f'{label}{j}'),1,True)
                    except ValueError as err:
                        print(label,j,err)
                        failed=True
        if not args.patterns: break
    if failed: sys.exit('FAIL memory comparison')
    print('PASS diagnostics')
if __name__=='__main__': main()
