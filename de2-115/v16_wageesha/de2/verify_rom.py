"""Independently reconstruct hardware coefficients and compare with reference."""
from pathlib import Path
import numpy as np
import model

def words(name,width=1):
    lines=Path('rom/'+name+'.hex').read_text().splitlines()
    assert all(len(s)==2*width for s in lines), name
    return np.array([int(s,16) for s in lines],dtype=np.int64)

def rows(name):
    return np.array([list(bytes.fromhex(s)[::-1]) for s in Path('rom/'+name+'.hex').read_text().splitlines()])
eq=np.testing.assert_array_equal
w=model.WEIGHTS
eq(rows('conv1_rows')[:6],w[0].reshape(6,25)%256)
eq(words('conv1_bias8',4)[:6],model.BIAS[0]%2**32)
for i in range(2):
    eq(words(f'conv{i+1}_scale',4),np.broadcast_to(np.asarray(model.SCALES[i]).ravel(),(len(w[i]),)))
for i in range(4):
    eq(words(f'conv2_{i}_weights'),w[1][4*i:4*i+4].ravel()%256)
    eq(words(f'conv2_{i}_bias',4),model.BIAS[1][4*i:4*i+4]%2**32)
r=rows('fc1')
for i,row in enumerate(r):
    offset,channel=divmod(i//2,16)
    eq(row,w[2][60*(i%2):60*(i%2+1),25*channel+offset]%256)
assert len(r)==800
eq(rows('fc2'),w[3].reshape(3,28,120).transpose(0,2,1).reshape(-1,28)%256)
eq(rows('fc3'),w[4].T%256)
print('PASS packed coefficients and channel scales')
