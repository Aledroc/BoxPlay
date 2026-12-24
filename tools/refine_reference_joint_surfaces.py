"""Repack only occluded joint cores, preserving all exposed art exactly."""
import re,io,json,gzip
from PIL import Image
import cairosvg
from rebuild_approved_character_atlas import *
p=O/'index.json';idx=json.loads(p.read_text())
for skin,c in C.items():
 data=idx['skins'][skin];region=(HERO_RECTS if skin in HERO_RECTS else ENEMY_RECTS)[skin]
 src_file='faithful-characters.png' if skin in list(HERO_RECTS)[:6] else '1000070850.png' if skin in HERO_RECTS else '1000070849.png'
 src=Image.open(SRC/src_file).convert('RGBA').crop(region);a,assigned,j=partition(src,c);w,h=src.size
 atlas=Image.open(O/f'{skin}.png').convert('RGBA')
 childmap={'upper_arm_left':'forearm_left','upper_arm_right':'forearm_right','forearm_left':'hand_left','forearm_right':'hand_right','thigh_left':'shin_left','thigh_right':'shin_right','shin_left':'foot_left','shin_right':'foot_right'}
 for d,view in data['directions'].items():
  mirror=int(d) in [3,4,5]
  for n,info in view.items():
   orig=mirror_name(n) if mirror else n
   master=V/skin/f'direction_{d}_{n}.svgz';svg=gzip.open(master,'rt').read();x0,y0,bw,bh=map(float,re.search('viewBox="([^"]+)"',svg).group(1).split());x1=x0+bw
   density=float(data['pixel_scale']);sc=c.H/h;jx,jy=j[orig];ground=data['ground'];orig_ground=(c.neck[0]*w,h-5)
   info['pivot']=[(x1-jx if mirror else jx-x0)*sc,(jy-y0)*sc]
   parent_name=info['parent'];pn=mirror_name(parent_name) if mirror else parent_name
   if pn=='root':info['joint']=[ground[0]+(jx-orig_ground[0])*sc*(-1 if mirror else 1),ground[1]+(jy-orig_ground[1])*sc]
   else:
    px,py=j[pn];info['joint']=[(jx-px)*sc*(-1 if mirror else 1),(jy-py)*sc]
   if orig.startswith('hand_'):
    ys,xs=np.where(assigned==PARTS.index(orig))
    if len(xs):info['hand']=[(float(np.median(xs))-jx)*sc*(-1 if mirror else 1),(float(np.median(ys))-jy)*sc]
   if 'hidden_rect' not in info:continue
   side=0 if orig.endswith('left') else 1
   fullw=c.armw[side]*w*.89 if orig.startswith(('upper_arm','forearm','hand')) else c.legw[side]*w*.89
   color=color_for(a,assigned==PARTS.index(orig),c.backbody);hidden=hidden_path(orig,j[orig],j.get(childmap.get(orig,'empty')),fullw,color)
   if mirror:hidden=f'<g transform="translate({x0+x1} 0) scale(-1 1)">{hidden}</g>'
   x,y,pxw,pxh=info['hidden_rect'];hs=f'<svg xmlns="http://www.w3.org/2000/svg" width="{pxw}" height="{pxh}" viewBox="{x0} {y0} {bw} {bh}">{hidden}</svg>'
   hi=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=hs.encode()))).convert('RGBA')
   atlas.paste(hi,(x,y));
   with gzip.open(V/skin/f'hidden_{d}_{n}.svgz','wt') as f:f.write(hs)
 atlas.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(O/f'{skin}.png',optimize=True)
 print(skin,flush=True)

p.write_text(json.dumps(idx,separators=(',',':')))
