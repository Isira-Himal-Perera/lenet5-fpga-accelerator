"""Fine tune V15 integer coefficients using straight-through fake quantization.
Run in a fresh V16 checkout. This writes only the requested NPZ checkpoint.
"""
import argparse
from pathlib import Path
import torch
import torch.nn.functional as F
import numpy as np
from evaluate import dataset
import model

def rounded(x):
    return x+(x.round()-x).detach()

def train(path,epochs,output):
    torch.manual_seed(16)
    torch.set_num_threads(3)
    data=dataset(path)
    x=torch.from_numpy(data['x_train']).unsqueeze(1)
    y=torch.from_numpy(data['y_train']).long()
    weights=[]
    bias=[]
    scales=[]
    for i,(w,b) in enumerate(zip(model.WEIGHTS,model.BIAS)):
        # Represent the same pretrained filter in new per-output units.
        ratio=np.maximum(abs(w).reshape(len(b),-1).max(1),1)/127 if i<2 else np.ones(len(b))
        if i<4:
            s=np.rint(ratio*model.SCALES[i]).astype(np.int64)
            scales.append(s)
        weights.append(torch.nn.Parameter(torch.tensor(w/ratio.reshape((-1,)+(1,)*(w.ndim-1)),dtype=torch.float32)))
        bias.append(torch.nn.Parameter(torch.tensor(b/ratio,dtype=torch.float32)))
    factors=[torch.tensor(s/2**32,dtype=torch.float32) for s in scales]
    optimizer=torch.optim.Adam([{'params':weights,'lr':0.035},{'params':bias,'lr':0.4}])
    for epoch in range(epochs):
        for ids in torch.randperm(len(y)).split(128):
            z=F.pad(x[ids].float(),(2,)*4)
            for i,(w,b) in enumerate(zip(weights,bias)):
                qw=rounded(w.clamp(-127,127))
                qb=rounded(b)
                if i<2:
                    z=F.conv2d(z,qw,qb)*factors[i][None,:,None,None]
                    z=F.max_pool2d(rounded(z.clamp(0,255)),2)
                else:
                    z=F.linear(z.flatten(1),qw,qb)
                    if i<4: z=rounded((z*factors[i]).clamp(0,255))
            loss=F.cross_entropy(z/3000,y[ids])
            optimizer.zero_grad()
            loss.backward()
            optimizer.step()
        print(epoch+1,loss.item(),flush=True)
        params={f'w{i}':w.detach().round().clamp(-127,127).numpy().astype(np.int64) for i,w in enumerate(weights)}
        params.update({f'b{i}':b.detach().round().numpy().astype(np.int64) for i,b in enumerate(bias)})
        params.update({f's{i}':s for i,s in enumerate(scales)})
        np.savez(output,**params)

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('archive')
    p.add_argument('--epochs',type=int,default=1)
    p.add_argument('--output',default='qat.npz')
    a=p.parse_args()
    train(a.archive,a.epochs,a.output)
