from PIL import Image
import numpy as np, sys
from collections import deque
im=np.array(Image.open('/mnt/user-data/uploads/d2f649a8-image.jpg').convert('L')).astype(float)
d=im<160
H,W=d.shape
lab=np.zeros(d.shape,int);n=0;comps=[]
for y,x in zip(*np.nonzero(d)):
    if lab[y,x]: continue
    n+=1;q=deque([(y,x)]);lab[y,x]=n;pts=[]
    while q:
        cy,cx=q.popleft();pts.append((cy,cx))
        for dy in (-1,0,1):
            for dx in (-1,0,1):
                ny,nx=cy+dy,cx+dx
                if 0<=ny<H and 0<=nx<W and d[ny,nx] and not lab[ny,nx]:
                    lab[ny,nx]=n;q.append((ny,nx))
    p=np.array(pts);comps.append((n,len(p),p[:,1].min(),p[:,1].max(),p[:,0].min(),p[:,0].max()))
for c in comps:
    if c[1]>20: print(c)
np.save('/tmp/lab.npy',lab)
