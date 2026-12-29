"""Exact, batched INT8 inference on the Keras MNIST archive."""
import argparse, hashlib, json
from pathlib import Path
import numpy as np
import model

def dataset(path):
    if hashlib.sha256(Path(path).read_bytes()).hexdigest() != '731c5ac602752760c8e48fbffcf8c3b850d9dc2a2aedcf2cc48468fc17b673d1':
        raise ValueError("Expected original Keras mnist.npz")
    return np.load(path,allow_pickle=False)

def predict(x,weights,bias,scales):
    x=np.pad(x[:,None].astype(np.int32),((0,0),(0,0),(2,2),(2,2)))
    for i,(w,b) in enumerate(zip(weights,bias)):
        if i<2:
            windows=np.lib.stride_tricks.sliding_window_view(x,(5,5),axis=(2,3))
            cols=windows.transpose(0,2,3,1,4,5).reshape(-1,w[0].size)
            dots=cols.astype(np.float64)@w.reshape(len(w),-1).T
            a=dots.astype(np.int64).reshape(len(x),*windows.shape[2:4],len(w)).transpose(0,3,1,2)+b[:,None,None]
        else:
            a=x.reshape(len(x),-1)@w.T+b
        if i==4: return a
        s=np.asarray(scales[i],dtype=np.int64).reshape(-1,1,1) if i<2 else scales[i]
        v=np.maximum(0,a)*s
        q,r=v>>32,v&0xffffffff
        x=np.minimum(255,q+((r>0x80000000)|((r==0x80000000)&((q&1)==1))))
        if i<2:
            n,c,h,_=x.shape
            x=x.reshape(n,c,h//2,2,h//2,2).max((3,5))

def evaluate(data,weights,bias,scales):
    scores=np.concatenate([predict(x,weights,bias,scales) for x in np.array_split(data['x_test'],100)])
    cm=np.zeros((10,10),int)
    np.add.at(cm,(data['y_test'],scores.argmax(1)),1)
    print(cm,cm.trace(),'/ 10000')
    return scores,cm

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('archive')
    p.add_argument('--out',default='mnist')
    p.add_argument('--board',help='compare a full ordered batch CSV')
    a=p.parse_args()
    scores,cm=evaluate(dataset(a.archive),model.WEIGHTS,model.BIAS,model.SCALES)
    np.savetxt(a.out+'.csv',cm,fmt='%d',delimiter=',')
    if a.board:
        hw=np.loadtxt(a.board,skiprows=1,delimiter=',',usecols=range(5,15),dtype=np.int64)
        np.testing.assert_array_equal(hw,scores)
        print('PASS all 100,000 logits')
