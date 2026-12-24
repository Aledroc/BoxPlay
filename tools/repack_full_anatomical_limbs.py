"""Complete articulated limb volumes along each individual's ACTUAL rest
joint vectors. Exposed approved artwork remains byte-identical. Occluded
surfaces never copy other anatomy; they extend the same part between joints.
"""
from pathlib import Path
import gzip,io,json,math,hashlib
from PIL import Image
import numpy as np,cairosvg
from rebuild_approved_character_atlas import C,HERO_RECTS,ENEMY_RECTS,SRC,O,V,PARTS,partition,color_for,colscale,poly,mirror_name
p=O/'index.json';idx=json.loads(p.read_text());links={'upper_arm_left':'forearm_left','upper_arm_right':'forearm_right','forearm_left':'hand_left','forearm_right':'hand_right','thigh_left':'shin_left','thigh_right':'shin_right','shin_left':'foot_left','shin_right':'foot_right'}
for skin,c in C.items():
 data=idx['skins'][skin];region=(HERO_RECTS if skin in HERO_RECTS else ENEMY_RECTS)[skin]
 src_file='faithful-characters.png' if skin in list(HERO_RECTS)[:6] else '1000070850.png' if skin in HERO_RECTS else '1000070849.png'
 src=Image.open(SRC/src_file).convert('RGBA').crop(region);a,assigned,j=partition(src,c);w,h=src.size;sc=c.H/h
 old=Image.open(O/f'{skin}.png').convert('RGBA');atlas=Image.new('RGBA',(2048,8192));x=y=4;row=0;checks=[]
 def pack(im):
  global x,y,row
  ww,hh=im.size
  if x+ww+8>atlas.width:x=4;y+=row+8;row=0
  assert y+hh<atlas.height,(skin,y,hh)
  atlas.alpha_composite(im,(x,y));r=[x,y,ww,hh];x+=ww+8;row=max(row,hh);return r
 for d,view in data['directions'].items():
  mirror=int(d) in [3,4,5]
  for n,info in view.items():
   ox,oy,ow,oh=info['rect'];im=old.crop((ox,oy,ox+ow,oy+oh));digest=hashlib.sha256(im.tobytes()).digest();info['rect']=pack(im);checks.append((info['rect'],digest))
   if n in ('torso','pelvis'):
    if 'hidden_rect' in info:
     ox,oy,ow,oh=info['hidden_rect'];info['hidden_rect']=pack(old.crop((ox,oy,ox+ow,oy+oh)))
    continue
   if n=='head':continue
   orig=mirror_name(n) if mirror else n;side=0 if orig.endswith('left') else 1;jx,jy=j[orig];mask=assigned==PARTS.index(orig)
   fullw=w*(c.armw[side] if orig.startswith(('upper_arm','forearm','hand')) else c.legw[side])*.89
   color=color_for(a,mask,c.backbody);dark=colscale(color,.68);light=colscale(color,1.22)
   if orig in links:
    cx,cy=j[links[orig]];dx=cx-jx;dy=cy-jy;length=max(5.0,math.hypot(dx,dy));u=np.array([dx,dy])/length;v=np.array([-u[1],u[0]]);joint=np.array([jx,jy])
    # Broad enough to be anatomically complete, narrow enough to remain
    # beneath the reference contour, no long protruding box patches.
    q=.40 if side==0 else .44
    def pt(t,z):return joint+u*length*t+v*fullw*z
    pts=[pt(-.13,-q*.67),pt(-.13,q*.67),pt(.14,q),pt(.91,q*.82),pt(1.15,q*.57),pt(1.15,-q*.57),pt(.91,-q*.82),pt(.14,-q)]
    mid=[pt(-.06,-q*.65),pt(.22,-q*.18),pt(.94,-q*.12),pt(1.07,-q*.55),pt(.85,-q*.76),pt(.14,-q*.9)]
    top=[pt(-.10,-q*.56),pt(-.10,q*.56),pt(.14,q*.86),pt(.22,-q*.4)]
   else:
    ys,xs=np.where(mask);dx=float(np.median(xs))-jx if len(xs) else 0;dy=float(np.median(ys))-jy if len(ys) else fullw*.45;length=max(fullw*.36,math.hypot(dx,dy)*1.5);norm=max(1.0,math.hypot(dx,dy));u=np.array([dx,dy])/norm if norm>1.0 else np.array([0.,1.]);v=np.array([-u[1],u[0]]);joint=np.array([jx,jy]);q=.31 if orig.startswith('hand') else .32
    def pt(t,z):return joint+u*length*t+v*fullw*z
    pts=[pt(-.11,-q*.65),pt(-.11,q*.65),pt(.26,q),pt(.90,q*.82),pt(1.11,q*.52),pt(1.11,-q*.55),pt(.88,-q*.81),pt(.26,-q)]
    mid=[pt(.02,-q*.58),pt(.24,-q*.14),pt(.91,-q*.13),pt(1.01,-q*.48),pt(.85,-q*.65),pt(.25,-q*.83)]
    top=[pt(-.08,-q*.57),pt(-.08,q*.57),pt(.18,q*.86),pt(.24,-q*.25)]
   def path(points):return 'M'+' L'.join(f'{p[0]:.2f} {p[1]:.2f}' for p in points)+'Z'
   body=poly(path(pts),color,'#14180e',2.4)+poly(path(mid),dark,'none',0)+poly(path(top),light,'none',0)
   x0=int(min(p[0] for p in pts))-4;y0=int(min(p[1] for p in pts))-4;x1=int(max(p[0] for p in pts))+5;y1=int(max(p[1] for p in pts))+5
   if mirror:body=f'<g transform="translate({x0+x1} 0) scale(-1 1)">{body}</g>'
   pxw=max(1,round((x1-x0)*sc*2));pxh=max(1,round((y1-y0)*sc*2));s=f'<svg xmlns="http://www.w3.org/2000/svg" width="{pxw}" height="{pxh}" viewBox="{x0} {y0} {x1-x0} {y1-y0}">{body}</svg>'
   hi=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=s.encode()))).convert('RGBA');info['hidden_rect']=pack(hi);info['hidden_pivot']=[(x1-jx if mirror else jx-x0)*sc,(jy-y0)*sc]
   with gzip.open(V/skin/f'hidden_{d}_{n}.svgz','wt') as f:f.write(s)
 atlas=atlas.crop((0,0,atlas.width,y+row+8))
 for rect,digest in checks:
  x0,y0,ww,hh=rect;assert hashlib.sha256(atlas.crop((x0,y0,x0+ww,y0+hh)).tobytes()).digest()==digest,(skin,rect)
 atlas.save(O/f'{skin}.png',optimize=True)
 print(skin,old.size,atlas.size,'visible RGBA byte-exact',flush=True)
p.write_text(json.dumps(idx,separators=(',',':')))
