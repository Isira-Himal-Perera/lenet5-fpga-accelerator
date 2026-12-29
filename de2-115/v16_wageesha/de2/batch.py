import argparse,struct,os,subprocess,time,tempfile,json,csv,re
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('--check',action='store_true')
p.add_argument('--addresses',type=Path,help='one decimal or hex SDRAM byte address per logical image')
p.add_argument('--base',type=int,default=0)
p.add_argument('--inspect',action='store_true',help='read pooled features for one image')
p.add_argument('--replay',action='store_true',help='reuse identical previous upload at the same base')
p.add_argument('--folder',type=Path)
p.add_argument('--mnist',type=Path,help='directory with uncompressed t10k IDX pair')
p.add_argument('--count',type=int)
p.add_argument('files',nargs='*',type=Path)
args=p.parse_args()
files=[x.resolve() for x in args.files]
if args.folder:
 files+=sorted(x.resolve() for x in args.folder.iterdir() if x.suffix.lower() in ('.png','.bmp','.jpg','.jpeg'))
 if not files: p.error('No images')
if args.mnist: args.mnist=args.mnist.resolve()
if args.addresses: args.addresses=args.addresses.resolve()
os.chdir(Path(__file__).resolve().parent)
root=Path('../sw/export')
refs=[list(map(int,re.findall(r'-?\d+',x)))[1:] for x in (root/'samples.txt').read_text().splitlines() if x.startswith('img_')]
def sample(i):
 return bytes.fromhex((root/f'input_img_{i}.hex').read_text())
def prepare(f):
 from PIL import Image,ImageOps
 im=Image.open(f).convert('RGBA')
 bg=Image.new('RGBA',im.size,'white')
 bg.alpha_composite(im)
 im=bg.convert('L')
 if im.getpixel((0,0))>127: im=ImageOps.invert(im)
 box=im.point(lambda x:255 if x>50 else 0).getbbox()
 if not box: raise ValueError(f'Empty image {f}')
 im=im.crop(box)
 im=im.resize(tuple(max(1,round(20*s/max(im.size))) for s in im.size),Image.Resampling.LANCZOS)
 out=Image.new('L',(32,32))
 out.paste(im,((32-im.width)//2,(32-im.height)//2))
 return out.tobytes()
def report(raw,n,base,labels,title,t=0,golden=False):
 if len(raw) not in (96*n,96*n+1576): raise ValueError('Incomplete transfer')
 matrix=[[0]*10 for _ in range(10)]
 rows=[]
 cycles=prev=0
 with open(title+'.csv','w',newline='') as f:
  w=csv.writer(f,lineterminator="\n")
  w.writerow(['slot','expected','prediction','core_cycles','elapsed_cycles']+list(range(10))+['conv1_begin','pool1_end','conv2_begin','pool2_end','fc1_begin','fc1_end','fc2_end','fc3_end','c1_pool_cycles','c2_pool_cycles','fc1_cycles','fc2_cycles','fc3_cycles','decision_cycles'])
  for i,(d,*v) in enumerate(struct.iter_unpack('<I10iIII8x8I',raw[:96*n])):
   scores=v[:10]
   c,end,slot=v[10:13]
   ts=v[13:]
   a,b,u,v2,j,k,l,m=ts
   if not (0<a<=u<b<=v2<=k<l<m<=c and u<=j<=v2):
    raise ValueError(f'Invalid overlapping stage timestamps: {ts}, total {c}')
   if slot!=base+i or end<=prev or c<2 or d!=max(range(10),key=scores.__getitem__): raise ValueError(f'Bad record {i}')
   if golden and [d]+scores!=refs[i%10][1:]: raise ValueError(f'Mismatch {i}')
   prev=end
   cycles+=c
   y=labels[i]
   if y!=None: matrix[y][d]+=1
   w.writerow([slot,y,d,c,end]+scores+ts+[b-a,v2-u,k-j,l-k,m-l,c-m])
   if len(rows)<1000: rows.append([slot,y,d,c,scores,ts])
 count=sum(map(sum,matrix))
 correct=sum(matrix[i][i] for i in range(10))
 msg=f'{n} frames · {50e6*n/cycles:,.1f} core images/s · {50e6*n/end:,.1f} images/s through last prediction'
 if t: msg+=f' · {n/t:.2f} images/s including host transfer and tool startup'
 if count: msg+=f' · {correct}/{count} correct ({correct/count:.2%})'
 print(title,msg)
 maps=list(raw[96*n:])
 page=Path('viewer.in').read_text().replace('@DATA@',json.dumps([title,msg,matrix,rows,maps]))
 Path(title+'.html').write_text(page)
 return bytes(maps)
if args.check:
 lines=Path('capture').read_text().splitlines()
 data=[bytes.fromhex(x[4:]) for x in lines if x.startswith('ROW ')]
 maps=bytes.fromhex(next(x[4:] for x in lines if x.startswith('MAP ')))
 if len(data)!=100: raise ValueError('Incomplete test')
 import model
 trace,_=model.infer(model.sample(0))
 if maps!=trace[1].tobytes()+trace[3].tobytes(): raise ValueError('Feature map mismatch')
 for name,n,b in [('inspect',1,0),('cross',33,32760),('high',33,99967),('replay',33,99967)]:
  report(b''.join(data[:n])+(maps if n==1 else b''),n,b,[refs[i%10][0] for i in range(n)],'sim-'+name,golden=True)
  data=data[n:]
 print('PASS 100 records, 1000 scores, 1576 feature bytes')
 raise SystemExit
golden=False
if args.mnist:
 if files: p.error('Choose one data source')
 x=(args.mnist/'t10k-images-idx3-ubyte').read_bytes()
 y=(args.mnist/'t10k-labels-idx1-ubyte').read_bytes()
 if struct.unpack('>4I',x[:16])!=(2051,10000,28,28) or struct.unpack('>2I',y[:8])!=(2049,10000) or len(x)!=7840016 or len(y)!=10008 or max(y[8:])>9: p.error('Invalid test data')
 labels=list(y[8:])
 def image(i):
  j=16+784*i
  return bytes(64)+b''.join(bytes(2)+x[k:k+28]+bytes(2) for k in range(j,j+784,28))+bytes(64)
elif files:
 labels=[int(f.name[0]) if re.match('[0-9]_',f.name) else None for f in files]
 def image(i): return prepare(files[i])
else:
 golden=True
 labels=[refs[i%10][0] for i in range(min(args.count or (1 if args.inspect else 10),100000))]
 def image(i): return sample(i%10)
n=len(labels) if args.count is None else args.count
if not 1<=n<=len(labels) or args.base<0 or args.base+n>100000 or (args.inspect and n!=1): p.error('Invalid range or inspection count')
addresses=[(args.base+i)*1024 for i in range(n)]
if args.addresses:
 addresses=[int(line,0) for line in args.addresses.read_text().splitlines() if line.strip()]
 if len(addresses)!=n: p.error('Supply exactly one address per image')
if any(a<0 or a%16 or a>0x063ffc00 for a in addresses):
 p.error('Image must be 16-byte aligned and fit below 0x06400000')
order=sorted(addresses)
if not args.replay and any(b-a<1024 for a,b in zip(order,order[1:])):
 p.error('Overlapping upload')
with tempfile.TemporaryDirectory() as d:
 f=Path(d)/'in'
 out=Path(d)/'out'
 with f.open('wb') as stream:
  stream.write((n+(args.inspect<<22)+(args.replay<<23)).to_bytes(3,'little')+args.base.to_bytes(3,'little'))
  for i,address in enumerate(addresses):
   stream.write(address.to_bytes(4,'little'))
   if not args.replay: stream.write(image(i))
 start=time.perf_counter()
 subprocess.run(['quartus_stp','-t','transfer.tcl'],env=dict(os.environ,LN_COMMANDS=str(f),LN_OUT=str(out),LN_BYTES=str(n*96+1576*args.inspect)),check=True)
 raw=out.read_bytes()
 if len(raw)!=96*n+1576*args.inspect: raise ValueError('Short reply')
 report(raw,n,args.base,labels,'board-results',time.perf_counter()-start,golden)
