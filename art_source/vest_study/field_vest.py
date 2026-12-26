#!/usr/bin/env python3
"""Illustrated fictional field vest. Textile costume only, not a technical armor model.
Separate front leaves, shoulder bridges, back panel and simple woven closure art.
"""
from pathlib import Path
import math
R=Path(__file__).resolve().parents[2]
W,H=176,164
O=(88,48);B=1.42;INK='#151811';OLIVE='#777e56';DARK='#4e5941';MID='#8f9469';LIGHT='#c4b887';WHEAT='#e4d1a1';EDGE='#414b35';LINING='#625d47'
def art(i,opened,worn,piece="all"):
 # The native side sprite is deliberately angled: broad near flank and
 # a narrow visible front face, not a pure orthographic edge-on ladder.
 theta=i*math.pi/4+(.31 if i==0 else 0.);c=math.cos(theta);s=math.sin(theta);parts=[]
 def P(v):x,y,z=v;return(O[0]+(-x*s-z*c)*B,O[1]+(y*.96+(x*c-z*s)*.36)*B)
 def dep(v):x,y,z=v;return x*c-z*s-.30*y
 def poly(vv,fill,stroke=0,col=INK):
  return '<path d="M'+' L'.join(f'{x:.2f} {y:.2f}' for x,y in map(P,vv))+'Z" fill="'+fill+'"'+(f' stroke="{col}" stroke-width="{stroke*B:.2f}" stroke-linejoin="round" stroke-linecap="round"' if stroke else '')+'/>'
 def line(vv,w,col):
  return '<path d="M'+' L'.join(f'{x:.2f} {y:.2f}' for x,y in map(P,vv))+'" fill="none" stroke="'+col+'" stroke-width="'+str(w*B)+'" stroke-linecap="round" stroke-linejoin="round"/>'
 def place(vv,a,delta=0.):parts.append((sum(map(dep,vv))/len(vv)+delta,a))
 # Wide soft rear silhouette and large calm panels.
 back=[(-19,13,9),(-14,4,9),(-7,1,9),(-5,9,10),(5,9,10),(7,1,9),(14,4,9),(19,13,9),(15,23,11),(18,43,9),(12,47,9),(-12,47,9),(-18,43,9),(-15,23,11)]
 if (piece in ("all","back")) and (not worn or s<.18):
  xcol=MID if c<.35 else OLIVE
  a=poly(back,xcol,2.7)
  a+=poly([(-18,15,9),(-10,11,10),(-9,27,11),(-14,36,9),(-18,43,9),(-15,23,11)],DARK)
  a+=poly([(-13,6,9),(-8,3,9),(-5,9,10),(5,9,10),(8,3,9),(13,6,9),(12,12,10),(-12,12,10)],LIGHT,1.)
  a+=poly([(-13,39,9),(13,39,9),(16,44,9),(12,47,9),(-12,47,9),(-16,44,9)],DARK,1.3)
  a+=line([(-13,22,10),(-5,25,11),(5,24,11),(13,22,10)],1.2,EDGE)
  for y in (17,23,29):a+=line([(-15,y+4,10),(-9,y,10)],1.7,WHEAT)
  a+=poly([(2,29,11),(12,27,10),(11,34,10),(3,36,10)],OLIVE,.9)
  a+=line([(4,30,11),(9,29,10)],.8,LIGHT)
  place(back,a)
 # Front leaves swing outward as an illustrated fabric opening.
 for sign in (-1,1):
  chosen="right" if sign<0 else "left"
  if piece not in ("all",chosen):continue
  def F(x,y,z=-10):
   taper=max(0.,min(1.,(y-7.)/33.))
   return (sign*(x+opened*(19.-x)*.58*taper),y,z-opened*(19.-x)*.42*taper)
  leaf=[F(17,11),F(14,3),F(7,1),F(6,11),F(2.4,16),F(.95,36),F(1.2,44),F(12,47),F(18,43),F(15,23)]
  side=[F(17,11,-7),F(15,23,-7),F(18,43,-7),F(12,47,-7),F(12,47),F(18,43),F(15,23),F(17,11)]
  vis=s>-.18 or (abs(s)<.75 and sign*c>0.)
  if not worn or vis:
   a=poly(side,DARK,1.8)
   a+=poly(leaf,MID if sign*c<.1 else OLIVE,2.5)
   a+=poly([F(7,4),F(13.5,4),F(15.8,11),F(11,14),F(6.6,11)],LIGHT,1.3)
   a+=poly([F(4.0,17),F(12.6,16),F(14.2,22),F(13.5,32),F(4,34),F(2.8,31)],OLIVE,1.2)
   a+=poly([F(4.2,18),F(12.2,17),F(13.1,21),F(5.3,22)],LIGHT)
   a+=poly([F(3,36),F(15.5,35),F(17,42),F(11.9,45),F(1.3,44)],DARK,1.2)
   a+=line([F(1.9,18),F(1.4,26),F(1.1,36),F(1.4,43)],.85,WHEAT)
   if sign*c>.1 or s>.5:
    for y in (25,29):a+=line([F(10,y+3),F(14,y)],1.45,LIGHT)
   # A simple abstract cloth flap, not functional armor construction.
   a+=poly([F(4.3,38),F(12,37),F(12,40),F(4.4,41)],LINING,.8)
   place(leaf,a,.25)
 # Top shoulder fabric spans the front and back panel. The central neck
 # space remains open; no texture laid over the helmet or arms.
 for sign in (-1,1):
  chosen="right" if sign<0 else "left"
  if piece not in ("all",chosen):continue
  shoulder=[(sign*7,1,-10),(sign*14,3,-10),(sign*15,2,-1),(sign*14,4,9),(sign*7,1,9),(sign*8,-1,-1)]
  if not worn or sign*c>-.35 or abs(s)>.65:
   a=poly(shoulder,LIGHT if sign*c<.15 else MID,2.2)
   a+=line([(sign*8,1,-7),(sign*9,-1,-1),(sign*8,1,6)],1.15,WHEAT)
   place(shoulder,a,.5)
 # The 01 native profile has a broad cloth flank below the armhole.
 # This original cosmetic textile face joins the front/back edge instead
 # of displaying two floating horizontal ribbons through the torso.
 if i==0 and piece in ("all","left"):
  flank=[(17,21,-8),(17,26,-2),(17,26,4),(17,20,8),(18,42,10),(15,46,7),(15,46,-7),(18,42,-9)]
  a=poly(flank,OLIVE,2.4)
  a+=poly([(17,21,-8),(17,26,-2),(17,26,4),(17,20,8),(17,30,7),(17,32,-7)],MID,.9)
  a+=poly([(17,35,-8),(17,33,8),(18,42,10),(15,46,7),(15,46,-7),(18,42,-9)],DARK,1.05)
  a+=line([(17,32,-7),(17,34,2),(17,32,8)],1.0,EDGE)
  for y in (28,33,38):a+=line([(17,y,3),(17,y+3,-2)],1.45,LIGHT)
  a+=line([(17,24,-7),(17,29,-5)],.8,WHEAT)
  place(flank,a,.8)
 # Short waist ribbon at the outer flank. It stays visual and unobtrusive.
 for sign in (-1,1):
  chosen="right" if sign<0 else "left"
  if piece not in ("all",chosen):continue
  side=[(sign*17,34,-8),(sign*17,34,8),(sign*18,41,9),(sign*18,41,-8)]
  if not worn or sign*c>-.10:
   a=poly(side,DARK,1.6)+line([(sign*17,36,-6),(sign*17,36,5)],.8,LIGHT)
   place(side,a)
 # In the closed front the textile tab joins the two visual leaves.
 if piece in ("all","tab") and opened<.12 and (not worn or s>.12):
  vv=[(-3.8,30,-12),(3.8,30,-12),(3.8,35,-12),(-3.8,35,-12)]
  a=poly(vv,LINING,1.2)+line([(-2.8,31,-12),(2.8,31,-12)],1.,WHEAT)
  place(vv,a,.55)
 return ''.join(a for _,a in sorted(parts,key=lambda e:e[0]))
for name,worn in [('vest_loose.svg',False),('vest_fitting.svg',True)]:
 cells=[]
 for row,opened in enumerate([1.,.875,.75,.625,.50,.375,.25,.125,0.]):
  for i in range(8):
   cells.append(f'<g transform="translate({W*i} {H*row})">{art(i,opened,worn)}</g>')
 out=R/'assets/stratagems/vest_study'/name
 out.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{8*W}" height="{9*H}" viewBox="0 0 {8*W} {9*H}">'+''.join(cells)+'</svg>\n')

# Same art, independent textile pieces for the separate shoulder-fitting phases.
pieces=("back","right","left","tab")
cells=[]
for part,piece in enumerate(pieces):
 for row,opened in enumerate([1.,.875,.75,.625,.50,.375,.25,.125,0.]):
  for i in range(8):
   k=(part*9+row)*8+i
   cells.append(f'<g transform="translate({W*(k%16)} {H*(k//16)})">{art(i,opened,False,piece)}</g>')
out=R/'assets/stratagems/vest_study/vest_parts.svg'
out.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{16*W}" height="{18*H}" viewBox="0 0 {16*W} {18*H}">'+''.join(cells)+'</svg>\n')
