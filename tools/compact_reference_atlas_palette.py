"""Losslessly retain every exposed reference RGBA color, compact hidden
anatomical surfaces to the same exact palette. Native hidden vectors stay
full quality; only the unobtrusive occluded layer is palette-mapped. No
visible pixels are modified, verified against the decoded output.
"""
from pathlib import Path
import json,os,hashlib
from PIL import Image
import numpy as np
R=Path(__file__).resolve().parents[1];O=R/'assets/characters/skeletons';meta=json.loads((O/'index.json').read_text());before=after=0
for skin,data in meta['skins'].items():
 p=O/f'{skin}.png';a=np.array(Image.open(p).convert('RGBA'));packed=a.view(np.uint32).reshape(a.shape[:2]);exposed={0};regions=[]
 for view in data['directions'].values():
  for info in view.values():
   x,y,w,h=info['rect'];cell=np.ascontiguousarray(packed[y:y+h,x:x+w]);exposed.update(int(v) for v in np.unique(cell));regions.append((x,y,w,h,hashlib.sha256(a[y:y+h,x:x+w].tobytes()).digest()))
 if len(exposed)>256:
  print('SKIP',skin,len(exposed),'exact exposed colors',flush=True);continue
 u,inv,counts=np.unique(packed.reshape(-1),return_inverse=True,return_counts=True)
 palette=list(sorted(exposed));mapping={v:i for i,v in enumerate(palette)}
 for i in np.argsort(counts)[::-1]:
  v=int(u[i])
  if v not in mapping:
   if len(palette)>=256:break
   mapping[v]=len(palette);palette.append(v)
 colors=np.array(palette,dtype=np.uint32).view(np.uint8).reshape(-1,4);uc=np.array(u,dtype=np.uint32).view(np.uint8).reshape(-1,4)
 def transform(c):
  f=c.astype(np.float32);f[:,:3]*=f[:,3:4]/255.0;f[:,3]*=1.6;return f
 cp=transform(colors);cu=transform(uc);lut=np.zeros(len(u),dtype=np.uint8)
 missed=[]
 for i,v in enumerate(u):
  k=mapping.get(int(v))
  if k is None:missed.append(i)
  else:lut[i]=k
 for i in range(0,len(missed),512):
  indexes=np.array(missed[i:i+512]);d=cu[indexes,None,:]-cp[None,:,:];lut[indexes]=np.argmin(np.sum(d*d,axis=2),axis=1).astype(np.uint8)
 dest=Image.fromarray(lut[inv].reshape(packed.shape),'P');rgb=list(colors[:,:3].flatten());rgb.extend([0]*(768-len(rgb)));dest.putpalette(rgb);dest.info['transparency']=bytes(colors[:,3]);q=p.with_suffix('.compact.png');dest.save(q,optimize=True)
 decoded=np.array(Image.open(q).convert('RGBA'))
 for x,y,w,h,digest in regions:assert hashlib.sha256(decoded[y:y+h,x:x+w].tobytes()).digest()==digest,(skin,x,y,'visible pixel changed')
 before+=p.stat().st_size;after+=q.stat().st_size;os.replace(q,p);print(skin,len(exposed),'preserved exact exposed colors, total palette',len(palette),flush=True)
print('Reference atlas bytes',before,'→',after,flush=True)
