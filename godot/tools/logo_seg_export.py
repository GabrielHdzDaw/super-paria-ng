from PIL import Image
import numpy as np
im=np.array(Image.open('/mnt/user-data/uploads/d2f649a8-image.jpg').convert('L')).astype(float)
lab=np.load('/tmp/lab.npy')
ids=[5,6,9,4,10,1,11,12,2,8,7,3]  # C H A F A T R O N I C S
ink=np.clip((235-im)/200,0,1)
# small comps -> nearest letter
own=np.zeros_like(lab)
cent={}
for k,i in enumerate(ids):
    ys,xs=np.nonzero(lab==i); cent[k]=(xs.mean(),ys.mean()); own[lab==i]=k+1
for l in np.unique(lab):
    if l==0 or l in ids: continue
    ys,xs=np.nonzero(lab==l); cx=xs.mean()
    k=min(cent,key=lambda k:abs(cent[k][0]-cx)); own[lab==l]=k+1
# grow ownership 3 px for antialias
for _ in range(3):
    g=own.copy()
    for dy,dx in ((1,0),(-1,0),(0,1),(0,-1)):
        s=np.roll(own,(dy,dx),(0,1)); m=(g==0)&(s>0); g[m]=s[m]
    own=g
S=0.55
out=[]
for k in range(12):
    m=(own==k+1)
    ys,xs=np.nonzero(m); x0,x1,y0,y1=xs.min()-2,xs.max()+3,ys.min()-2,ys.max()+3
    a=(ink*m)[y0:y1,x0:x1]
    A=Image.fromarray((a*255).astype(np.uint8))
    w,h=max(1,round(A.width*S)),max(1,round(A.height*S))
    A=np.array(A.resize((w,h),Image.LANCZOS)).astype(float)/255
    A=np.where(A>0.38,1.0,0.0)
    rgba=np.zeros((h,w,4),np.uint8); rgba[...,0:3]=(20,11,31); rgba[...,3]=(A*255).astype(np.uint8)
    Image.fromarray(rgba).save('/home/user/super-paria-ng/godot/assets/art/studio/logo_%02d.png'%k)
    out.append((round(x0*S),round(y0*S)))
mx=min(o[0] for o in out); my=min(o[1] for o in out)
print([(x-mx,y-my) for x,y in out])
