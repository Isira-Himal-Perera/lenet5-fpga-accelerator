# RV32I assembler for the batch scheduling loop. x1=current slot, x2=end,
# x3=poll scratch, x4=next slot. Register offsets are byte addresses.
from pathlib import Path
words=[]
def emit(w,comment): words.append((w,comment))
def ld(r,a): emit(a<<20|0x2003|r<<7,f'lw x{r},{a}(zero)')
def st(r,a): emit((a>>5)<<25|r<<20|0x2023|(a&31)<<7,f'sw x{r},{a}(zero)')
def branch(r,s,target,ne=False):
 d=(target-len(words))*4
 emit(((d>>12&1)<<31)|((d>>5&63)<<25)|s<<20|r<<15|ne<<12|((d>>1&15)<<8)|((d>>11&1)<<7)|99,f'b{"ne" if ne else "eq"} x{r},x{s},{target*4}')
def wait(a):
 i=len(words)
 ld(3,a)
 branch(3,0,i)
wait(256)
ld(1,260)
ld(2,264)
st(1,272) # prime
loop=len(words)
wait(268) # DMA free
st(1,276) # launch
emit(0x00108213,'addi x4,x1,1')
branch(4,2,len(words)+2)
st(4,272) # prefetch
wait(280)
wait(268)
st(1,284) # spill
wait(268)
emit(0x00108093,'addi x1,x1,1')
branch(1,2,loop,True)
st(1,288)
branch(0,0,0)
p=Path('ip/rv_control/rv_control.sv')
s=p.read_text()
p.write_text(s.split('// BEGIN')[0]+'// BEGIN\n'+''.join(f"  {4*i}: rd=32'h{w:08x}; // {c}\n" for i,(w,c) in enumerate(words))+'  // END'+s.split('// END')[1])
