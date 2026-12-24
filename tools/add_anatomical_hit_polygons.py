"""Derive small convex anatomy outlines from the independent transparent art.
These are game collision outlines, not rectangular packing bounds. Preserve
16 vertices maximum for inexpensive actual projectile ray queries.
"""
from pathlib import Path
import json,math
from PIL import Image
R=Path(__file__).resolve().parents[1]
O=R/'assets/characters/skeletons'
def cross(o,a,b):return (a[0]-o[0])*(b[1]-o[1])-(a[1]-o[1])*(b[0]-o[0])
def hit_polygon(alpha):
 mask=alpha.point(lambda x:255 if x>100 else 0)
 box=mask.getbbox()
 if not box:return []
 x1,y1,x2,y2=box;px=mask.load();pts=[]
 for y in range(y1,y2):
  xs=[x for x in range(x1,x2) if px[x,y]]
  if xs:pts+=[(xs[0],y),(xs[-1]+1,y+1)]
 pts=sorted(set(pts));lo=[];hi=[]
 for p in pts:
  while len(lo)>=2 and cross(lo[-2],lo[-1],p)<=0:lo.pop()
  lo.append(p)
 for p in reversed(pts):
  while len(hi)>=2 and cross(hi[-2],hi[-1],p)<=0:hi.pop()
  hi.append(p)
 hull=lo[:-1]+hi[:-1]
 while len(hull)>16:
  i=min(range(len(hull)),key=lambda i:abs(cross(hull[i-1],hull[i],hull[(i+1)%len(hull)])))
  hull.pop(i)
 if len(hull)<3:return []
 return [list(p) for p in hull]
if __name__=='__main__':
 p=O/'index.json';idx=json.loads(p.read_text());n=0
 for skin,data in idx['skins'].items():
  if not data.get('approved_ref'):continue
  tex=Image.open(O/(skin+'.png')).convert('RGBA').getchannel('A')
  for view in data['directions'].values():
   for part in view.values():
    x,y,w,h=part['rect'];poly=hit_polygon(tex.crop((x,y,x+w,y+h)))
    if poly:part['hit_polygon']=poly;n+=1
 p.write_text(json.dumps(idx,separators=(',',':')))
 print(n,'reference artwork-aligned hit outlines')
