#!/usr/bin/env python3
"""Additional hand-held views of the approved fictional canvas prop.
Artwork only: original depth/yaw/tilt atlas for the dressing study.
Both loose webbing loops attach to the same body-facing surface.
"""
from pathlib import Path
import math
from softpack import uv, O, B
R=Path(__file__).resolve().parents[2]
W,H,COLS,COUNT=192,180,10,24
PITCHES=(-12,-6,0,6,12)
body_cells=[];complete_cells=[]
def loose_loops(theta,pitch):
 c,s=math.cos(theta),math.sin(theta);pc,ps=math.cos(pitch),math.sin(pitch)
 def tilted(v):
  x,y,z=v;dy=y-23.;dz=z-23.5
  return (x,23.+dy*pc-dz*ps,23.5+dy*ps+dz*pc)
 def proj(v):
  x,y,z=tilted(v);return (O[0]+(-x*s-z*c)*B,O[1]+(y*.96+(x*c-z*s)*.36)*B)
 def mark(vv,fill,stroke,edge):
  return '<path d="M'+' L'.join(f'{x:.2f} {y:.2f}' for x,y in map(proj,vv))+'Z" fill="'+fill+'" stroke="'+edge+'" stroke-width="'+str(stroke*B)+'" stroke-linejoin="round"/>'
 def path(vv,stroke,edge):
  return '<path d="M'+' L'.join(f'{x:.2f} {y:.2f}' for x,y in map(proj,vv))+'" fill="none" stroke="'+edge+'" stroke-width="'+str(stroke*B)+'" stroke-linecap="round" stroke-linejoin="round"/>'
 out=[]
 for X in (-11.6,11.3):
  vv=[(X,7.,11.4),(X,13.,1.5),(X*.98,19.,-2.7),(X*.98,25.,-2.5),(X,32.,1.8),(X,36.,11.4)]
  width=2.1
  band=[(x-width,y,z) for x,y,z in vv]+[(x+width,y,z) for x,y,z in vv[::-1]]
  out.append((X*c,mark(band,'#78805a',1.55,'#1c2218')+path([(x-.65,y,z-.18) for x,y,z in vv[1:-1]],.9,'#c5b687')))
 return ''.join(v for _,v in sorted(out)),s
for row,p in enumerate(PITCHES):
 for yaw in range(COUNT):
  theta=2*math.pi*yaw/COUNT
  pivot=(O[0]-23.5*math.cos(theta)*B,O[1]+(23.*.96-23.5*math.sin(theta)*.36)*B)
  body,_=uv(yaw*8/COUNT,math.radians(p))
  loops,side=loose_loops(theta,math.radians(p))
  k=row*COUNT+yaw
  x=(k%COLS)*W+W/2-pivot[0];y=(k//COLS)*H+H/2-pivot[1]
  body_cells.append(f'<g transform="translate({x:.4f} {y:.4f})">{body}</g>')
  visible=loops+body if side<.02 else body+loops
  complete_cells.append(f'<g transform="translate({x:.4f} {y:.4f})">{visible}</g>')
for name,cells in [('field_canvas_pack_hand_views.svg',body_cells),('field_canvas_pack_loose_views.svg',complete_cells)]:
 out=R/'assets/stratagems/supply_flight'/name
 out.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W*COLS}" height="{H*math.ceil(len(cells)/COLS)}" viewBox="0 0 {W*COLS} {H*math.ceil(len(cells)/COLS)}">'+''.join(cells)+'</svg>\n')
print(f'{len(body_cells)} original projected views, one canvas prop')
