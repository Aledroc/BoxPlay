#!/usr/bin/env python3
"""Build a static miniature of a river crossing from shipped Black Lotus art.
This editorial diorama is *not* a capture of a live mission or a new map.
Run from anywhere; only the preview directory is written. Pillow + numpy.
"""
from pathlib import Path
import math, json, random
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/ui/field_catalogue'
W,H=896,448
Y,X=np.mgrid[:H,:W].astype(float)
L=Image.Resampling.LANCZOS
F=ROOT/'assets/missions/foliage'; T=ROOT/'assets/missions/terrain'
def clamp01(a): return np.clip(a,0.,1.)
def smooth(a,b,x):
 q=clamp01((x-a)/(b-a));return q*q*(3.-2.*q)
def rgb(a):return Image.fromarray(np.uint8(np.clip(a,0,255)),'RGB')
def terrain(name,step,offset):
 p=Image.open(T/(name+'.png')).convert('RGBA').convert('RGB');p=p.resize((step[0],step[1]),L);p=np.asarray(p,dtype=float)
 return p[(Y.astype(int)+offset[1])%p.shape[0],(X.astype(int)+offset[0])%p.shape[1]]
def mix(a,b,q):return a+(b-a)*q[:,:,None]
def silhouette(id,direction):
 data=json.loads((ROOT/'assets/characters/skeletons/index.json').read_text())['skins'][id]
 atlas=Image.open(ROOT/data['atlas'].removeprefix('res://')).convert('RGBA'); den=data['pixel_scale']; d=data['directions'][str(direction)]
 absolute={}
 def point(k):
  if k not in absolute:
   q=np.array(d[k]['joint']);p=d[k].get('parent','root')
   absolute[k]=point(p)+q if p in d else q
  return absolute[k]
 front='left' if direction in [0,1,7] else 'right';far='right' if front=='left' else 'left'
 order=(['upper_arm_'+far,'forearm_'+far,'hand_'+far]+[s+'_'+l for l in [far,front] for s in ['foot','shin','thigh']]+['pelvis','torso','upper_arm_'+front,'forearm_'+front,'hand_'+front,'head'])
 frame=Image.new('RGBA',(900,750))
 for part in order:
  if part not in d: continue
  info=d[part];rx,ry,rw,rh=info.get('independent_rect',info['rect']);px,py=info.get('independent_pivot',info['pivot']);q=point(part)
  frame.alpha_composite(atlas.crop((rx,ry,rx+rw,ry+rh)),(int(round((q[0]-px)*den)),int(round((q[1]-py)*den))))
 box=frame.getbbox();assert box, id
 return frame.crop(box)
def build():
 OUT.mkdir(parents=True,exist_ok=True)
 # Wide outside bend, narrower at the bridge; muddy shallows and discontinuous
 # wet banks sample the game's actual palette and source soil/water textures.
 curve=443.+.48*(Y-222.)-20.*np.sin((Y-210.)/85.)+5.0*np.sin(Y/31.)
 width=48.+24.*smooth(40,190,abs(Y-212.))+5.5*np.sin(Y/54.)
 shore=X-curve; dist=abs(shore)-width
 rag=3.0*np.sin(Y*.115+shore*.042)+1.4*np.sin(Y*.4)
 grass=terrain('grass',(354,341),(23,19));moss=terrain('moss',(379,350),(18,73));mud=terrain('mud',(334,292),(29,65));silt=terrain('silt',(400,345),(91,102));water=terrain('river_water',(285,143),(3,21))
 soil=mix(grass,moss,.56+.17*np.sin(X/80.+Y/95.)+.11*np.sin(X/31.-Y/39.))
 route=219.-.47*(X-442.)+6.*np.sin(X/79.)+1.6*np.sin(X/19.)
 road=(1.-smooth(13.,29.,abs(Y-route)+4.*np.sin(X*.09)+1.7*np.sin(X*.23)))*smooth(-5,21,dist+rag)
 slope=mix(mud,silt,.25+.1*np.sin(X/10.+Y/7.))
 soil=mix(soil,slope,road*.98); soil=mix(soil,mud,(1.-smooth(5.,23.,dist+rag))*.98)
 water=mix(water*.76+np.array([3,5,7]),silt*np.array([.78,.83,.68]),smooth(-22.,4.,dist+rag)*.82)
 base=mix(soil,water,1.-smooth(-1.,1.,dist+rag))
 base=rgb(base).convert('RGBA')
 # Low ripples only on water; no mirrored props or screen-wide shine.
 rng=random.Random(938); rip=Image.new('RGBA',(W,H));rd=ImageDraw.Draw(rip); rm=Image.new('L',(W,H));md=ImageDraw.Draw(rm)
 for i in range(220):
  y=rng.randrange(H); mid=int(curve[y,0]); x=mid+rng.randint(-100,100)
  if x<0 or x>=W or dist[y,x]>-6:continue
  length=rng.randrange(3,14); dx=rng.random()*1.8
  if rng.random()<.30:length*=2
  rd.line([(x-length,y+dx),(x-2,y),(x+length*.4,y-.6)],fill=(175,193,153,rng.randrange(12,40)),width=1)
  if abs(x-464)<58 and 133<y<355:md.line([(x-length,y+dx),(x-1,y),(x+length*.4,y-.6)],fill=rng.randrange(55,165),width=rng.choice([1,1,2]))
 # A few short broken reflections run immediately below where the signal passes.
 for r in range(34):
  y=rng.randrange(88,336);x=round(curve[y,0]+rng.uniform(-28,21))
  if dist[y,x]>-6:continue
  length=rng.uniform(3.0,13.)*(.75+abs(y-200.)/350.)
  md.line([(x-length,y+1),(x-1,y),(x+length*.3,y)],fill=rng.randrange(85,185),width=1)
 base.alpha_composite(rip)
 cast=Image.new('L',(W,H))
 ys=[]
 def prop(file,x,y,h,sx=1.0,mirror=False):
  p=Image.open(F/(file+'.png')).convert('RGBA');p=p.crop(p.getbbox());ys.append((y,p,x,h,sx,mirror,file))
 # Curate banks by height instead of a ring of identical bushes.
 for spec in [
 ('jungle_tree_banyan',39,74,181),('approved_palm',248,29,100),('jungle_bush_pandanus',190,35,38),('approved_bamboo',358,23,71),
 ('approved_palm',735,27,118),('jungle_bush_ginger',684,21,37),('approved_bush',623,23,31),('approved_stone',829,42,38),
 ('approved_bamboo',837,98,113),('approved_fern',806,111,30),('approved_fern',763,94,19),('approved_bush',103,96,44),
 ('approved_fern',35,125,30),('jungle_bush_taro',181,65,21),('marsh_cattail',382,92,29),('approved_stone',329,107,27),
 ('marsh_lotus',415,134,13),('approved_log',748,157,31),('marsh_rush',535,124,20),('approved_bamboo',60,208,109),
 ('approved_fern',23,224,31),('jungle_bush_pandanus',105,219,28),('approved_stone',634,217,27),('approved_fern',668,226,26),
 ('jungle_tree_leaning',880,263,152),('approved_bush',823,272,46),('marsh_lotus',452,272,14),('marsh_rush',396,295,19),
 ('approved_fern',198,336,23),('approved_bush',144,335,33),('approved_stone',595,356,29),('marsh_lotus',524,366,14),
 ('approved_bamboo',739,364,91),('approved_fern',695,373,26),('jungle_bush_ginger',795,381,42),('marsh_cattail',628,405,30),
 ('approved_log',209,433,44),('approved_bamboo',12,449,136),('approved_fern',64,446,42),('jungle_bush_taro',115,455,39),
 ('approved_palm',889,493,164),('approved_bush',814,483,53),('marsh_rush',452,445,26),('approved_stone',342,429,22)]:
  prop(*spec)
 p=Image.open(F/'approved_bridge.png').convert('RGBA');p=p.crop(p.getbbox());ys.append((293,p,454,155,1.,False,'bridge'))
 ys.append((294,silhouette('boxhead',7),295,79,1.,False,'hero'))
 ys.append((168,silhouette('zombie',3),566,88,1.,False,'infected'))
 # Soft contact is kept very subtle; no dark floor discs. Facing is in the
 # atlas; skeleton part sockets and painted boot overlaps come from the game.
 for y,p,x,h,sx,flip,name in sorted(ys,key=lambda z:z[0]):
  w=round(h*p.width/p.height*sx);p=p.resize((w,h),L)
  if flip:p=p.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
  pos=(round(x-w/2),round(y-h))
  if name!='bridge':
   # Debossed subtle cast silhouette, never a painted oval.
   sh=p.getchannel('A').resize((w,max(2,int(h*.23))),L).transpose(Image.Transpose.FLIP_TOP_BOTTOM)
   sil=Image.new('RGBA',sh.size,(18,24,17,0));sil.putalpha(sh.point(lambda n:int(n*.145)))
   base.alpha_composite(sil,(pos[0]+max(2,h//16),y-int(.06*h)))
  # For this miniature, any source-facing coat, slat or leaf keeps its print.
  # The opposite side casts a short readable silhouette on the revealed plate.
  cast0=Image.new('L',(W,H))
  sx=x-484.;sy=y-176.
  vec=np.array([sx,sy*1.12]);vec=vec/(np.linalg.norm(vec)+.001)
  sx,sy=float(vec[0])*h*.30,float(vec[1])*h*.18
  ah=np.asarray(p.getchannel('A'));offset=np.arange(h,0,-1)/h
  for iy,fac in enumerate(offset):
   if iy%2:continue
   yy=round(y+sy*fac-(h-iy)*.075)
   if not 0<=yy<H:continue
   xx=round(pos[0]+fac*sx);a0=max(0,-xx);a1=min(w,W-xx)
   if a0<a1:
    row=Image.fromarray(np.uint8(ah[iy:iy+1,a0:a1]*.70),'L')
    cast0.paste(row,(max(0,xx),yy))
  if name!='bridge':cast=ImageChops.lighter(cast,cast0.filter(ImageFilter.MaxFilter(3)))
  base.alpha_composite(p,pos)
  # The water highlight mask must not appear on top of bridge, leaves or actors.
  occ=Image.new('L',(W,H));occ.paste(p.getchannel('A'),pos);rm=ImageChops.subtract(rm,occ);cast=ImageChops.subtract(cast,occ)
 base=base.convert('RGB');A=np.asarray(base,dtype=float)
 lum=A[:,:,0]*.299+A[:,:,1]*.587+A[:,:,2]*.114
 # Keep print-ink outlines and local contrast. Hue of untouched vegetation is
 # cool petrol; amber light retains the art's cream edges rather than washing it.
 moon=clamp01(.78+.18*np.sin(X/175.-Y/192.)+.08*(1.-Y/H))
 n=A*np.array([.096,.154,.167])+lum[:,:,None]*np.array([.151,.213,.252])+np.array([5,12,17])
 n=n*(.87+.13*moon[:,:,None])
 lit=(A*np.array([.93,.89,.73])+np.array([8,10,9]))*(1.-np.asarray(cast.filter(ImageFilter.GaussianBlur(1.0)),dtype=float)[:,:,None]/255.*.38)
 rgb(n).save(OUT/'river_night.png',optimize=True); rgb(lit).save(OUT/'river_lamplit.png',optimize=True)
 rm.save(OUT/'river_glints.png',optimize=True)
if __name__=='__main__':build()
