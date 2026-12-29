"""Export a trained checkpoint into the current V16 tree. Run on a clean copy."""
from pathlib import Path
import json
import argparse
import numpy as np
import model

def write(path,values,width=2):
    values=np.asarray(values).ravel()
    Path(path).write_text(''.join(f'{int(x)%(16**width):0{width}x}\n' for x in values))

def packed(path,rows):
    Path(path).write_text(''.join(bytes(r[::-1].astype('int8')).hex()+'\n' for r in rows))

def export(z):
    w=[z[f'w{i}'].astype(np.int64) for i in range(5)]
    b=[z[f'b{i}'].astype(np.int64) for i in range(5)]
    scales=[z[f's{i}'].astype(np.int64) for i in range(4)]
    for i,(v,t,shape) in enumerate(zip(w,b,model.SHAPES)):
        if v.shape!=shape or t.shape!=(shape[0],) or np.max(abs(v))>127 or np.max(abs(t))>=2**30:
            raise ValueError(f'Bad coefficients in layer {i}')
        if i<4 and (scales[i].shape!=t.shape or np.any(scales[i]<=0) or np.any(scales[i]>=2**31)):
            raise ValueError('Bad Q32 factors')
        if 2<=i<4 and not np.all(scales[i]==model.SCALES[i]):
            raise ValueError('Dense scaling must match core.sv')
    for i,name in enumerate(model.LAYERS):
        write(model.EXPORT/f'{name}_weights.hex',w[i])
        write(model.EXPORT/f'{name}_bias.hex',b[i],8)
    for i in range(2): write(f'rom/conv{i+1}_scale.hex',scales[i],8)
    packed('rom/conv1_rows.hex',np.pad(w[0].reshape(6,25),((0,2),(0,0))))
    write('rom/conv1_bias8.hex',np.pad(b[0],(0,2)),8)
    for g in range(4):
        write(f'rom/conv2_{g}_weights.hex',w[1][4*g:4*g+4])
        write(f'rom/conv2_{g}_bias.hex',b[1][4*g:4*g+4],8)
    # FC1 issues both output groups at each (spatial offset, channel).
    packed('rom/fc1.hex',w[2].reshape(2,60,16,25).transpose(3,2,0,1).reshape(-1,60))
    packed('rom/fc2.hex',w[3].reshape(3,28,120).transpose(0,2,1).reshape(-1,28))
    packed('rom/fc3.hex',w[4].T)
    model.WEIGHTS=w
    model.BIAS=b
    model.SCALES=tuple(s[:,None,None] for s in scales[:2])+tuple(int(s[0]) for s in scales[2:])
    meta=dict(source='QAT with output-channel convolution factors',q32=dict(zip(model.LAYERS,[
        scales[0].tolist(),scales[1].tolist(),*model.SCALES[2:]])))
    (model.EXPORT/'requant.json').write_text(json.dumps(meta,indent=2)+'\n')
    lines=[]
    import re
    for i,line in enumerate((model.EXPORT/'samples.txt').read_text().splitlines()):
        label=int(re.search('true_label=([0-9])',line).group(1))
        trace,logits=model.infer(model.sample(i))
        lines.append(f'img_{i}: true_label={label}, q_pred={logits.argmax()}, logits={logits.tolist()}')
        if i==0:
            maps=[model.sample(i),*trace]
            (model.EXPORT/'golden_img_0.txt').write_text('\n\n'.join(
                f'=== tensor{j} ===\n'+' '.join(map(str,m.ravel())) for j,m in enumerate(maps))+'\n')
    (model.EXPORT/'samples.txt').write_text('\n'.join(lines)+'\n')

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('checkpoint')
    export(np.load(parser.parse_args().checkpoint,allow_pickle=False))
