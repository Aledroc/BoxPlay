"""Draw independent complete torso and compact pelvis surfaces behind the
exact exposed reference art. No arm or leg pixels are copied into another
body part. Preserve all existing visible atlas pixels losslessly.
"""
from pathlib import Path
import gzip,io,json,sys
from PIL import Image
import numpy as np,cairosvg
from rebuild_approved_character_atlas import C,HERO_RECTS,ENEMY_RECTS,SRC,O,V,PARTS,partition,color_for,colscale,poly
p=O/'index.json';idx=json.loads(p.read_text())
for skin,c in C.items():
 data=idx['skins'][skin];region=(HERO_RECTS if skin in HERO_RECTS else ENEMY_RECTS)[skin]
 src_file='faithful-characters.png' if skin in list(HERO_RECTS)[:6] else '1000070850.png' if skin in HERO_RECTS else '1000070849.png'
 src=Image.open(SRC/src_file).convert('RGBA').crop(region);a,assigned,j=partition(src,c);w,h=src.size;sc=c.H/h
 old=Image.open(O/f'{skin}.png').convert('RGBA');atlas=Image.new('RGBA',(old.width,old.height+4000));atlas.alpha_composite(old);x=4;y=old.height+4;row=0
 for d,view in data['directions'].items():
  mirror=int(d) in [3,4,5]
  for n in ('torso','pelvis'):
   info=view[n];jx,jy=j[n]
   if 'hidden_rect' in info:continue
   if n=='torso':
    left=(c.shoulder[0]+c.armw[0]*.15)*w;right=(c.shoulder[1]-c.armw[1]*.13)*w
    top=c.neck[1]*h+.012*h;bottom=(min(c.hip[2],c.hip[3])+.020)*h
    f=color_for(a,assigned==PARTS.index('torso'),c.backbody);side=colscale(f,.72);topcol=colscale(f,1.18);wid=right-left
    mid=left+wid*.20;neck=c.neck[0]*w
    body=poly(f'M{left+wid*.10} {top+wid*.15} L{neck-wid*.21} {top} L{neck+wid*.21} {top} L{right-wid*.09} {top+wid*.13} L{right} {bottom-wid*.09} L{neck+wid*.15} {bottom+wid*.05} L{left+wid*.045} {bottom}Z',f,'#14180e',3.2)
    body+=poly(f'M{left+wid*.10} {top+wid*.15} L{neck-wid*.21} {top} L{neck+wid*.21} {top} L{right-wid*.09} {top+wid*.13} L{mid} {top+wid*.22}Z',topcol,'none',0)
    body+=poly(f'M{left+wid*.10} {top+wid*.15} L{mid} {top+wid*.22} L{mid} {bottom+wid*.01} L{left+wid*.045} {bottom}Z',side,'none',0)
   else:
    left=(c.hip[0]-.115)*w;right=(c.hip[1]+.105)*w
    top=(min(c.hip[2],c.hip[3])-.025)*h;bottom=(max(c.hip[2],c.hip[3])+.075)*h
    f=color_for(a,assigned==PARTS.index('pelvis'),c.backbody);side=colscale(f,.75);topcol=colscale(f,1.14);wid=right-left
    body=poly(f'M{left+wid*.07} {top} L{right-wid*.06} {top-wid*.015} L{right} {bottom-wid*.11} L{right-wid*.13} {bottom+wid*.02} L{left+wid*.10} {bottom} L{left} {bottom-wid*.10}Z',f,'#15190f',3.0)
    body+=poly(f'M{left+wid*.07} {top} L{right-wid*.06} {top-wid*.015} L{right-wid*.03} {top+wid*.12} L{left+wid*.10} {top+wid*.13}Z',topcol,'none',0)
    body+=poly(f'M{left+wid*.07} {top} L{left+wid*.17} {top+wid*.12} L{left+wid*.20} {bottom} L{left+wid*.1} {bottom} L{left} {bottom-wid*.1}Z',side,'none',0)
   x0=int(left)-5;y0=int(top)-6;x1=int(right)+6;y1=int(bottom)+10
   pxw=max(1,round((x1-x0)*sc*2));pxh=max(1,round((y1-y0)*sc*2))
   if mirror:body=f'<g transform="translate({x0+x1} 0) scale(-1 1)">{body}</g>'
   s=f'<svg xmlns="http://www.w3.org/2000/svg" width="{pxw}" height="{pxh}" viewBox="{x0} {y0} {x1-x0} {y1-y0}">{body}</svg>'
   im=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=s.encode()))).convert('RGBA')
   if x+pxw+8>atlas.width:x=4;y+=row+8;row=0
   atlas.alpha_composite(im,(x,y));info['hidden_rect']=[x,y,pxw,pxh];info['hidden_pivot']=[(x1-jx if mirror else jx-x0)*sc,(jy-y0)*sc]
   with gzip.open(V/skin/f'hidden_{d}_{n}.svgz','wt') as f:f.write(s)
   x+=pxw+8;row=max(row,pxh)
 atlas=atlas.crop((0,0,atlas.width,y+row+8));assert atlas.crop((0,0,old.width,old.height)).tobytes()==old.tobytes()
 atlas.save(O/f'{skin}.png',optimize=True)
 print(skin,old.size,atlas.size,flush=True)
p.write_text(json.dumps(idx,separators=(',',':')))
