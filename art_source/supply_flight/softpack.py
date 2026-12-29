#!/usr/bin/env python3
"""One original faceted canvas costume, rotated through eight camera views.
No mechanical drawings: the model is a sewn bag with a roll, broad tapes and hem.
The second SVG row contains only the little visible shoulder ribbons.
"""
from pathlib import Path
import math
R=Path(__file__).resolve().parents[2];INK='#141811';B=1.32;O=(64,35)
def uv(i, pitch=0., kind="radio"):
 a=i*math.pi/4;c=round(math.cos(a),8);s=round(math.sin(a),8)
 pc,ps=math.cos(pitch),math.sin(pitch)
 def tilted(v):
  if pitch==0.:return v
  x,y,z=v;dy=y-23.;dz=z-23.5
  return (x,23.+dy*pc-dz*ps,23.5+dy*ps+dz*pc)
 def d(v):
  x,y,z=tilted(v);return x*c-z*s
 def proj(v):
  x,y,z=tilted(v);return (O[0]+(-x*s-z*c)*B,O[1]+(y*.96+(x*c-z*s)*.36)*B)
 def mark(verts,fill,stroke=0,color=INK,closed=True):
  pts=[proj(v) for v in verts];ss='M'+' '.join((('' if k==0 else 'L')+f'{x:.2f} {y:.2f}') for k,(x,y) in enumerate(pts))+('Z' if closed else '')
  return '<path d="'+ss+'" fill="'+fill+'"'+(f' stroke="{color}" stroke-width="{stroke*B:.2f}" stroke-linecap="round" stroke-linejoin="round"' if stroke else '')+'/>'
 def line(verts,w,col):return mark(verts,'none',w,col,False)
 def silhouette(vv,base,w):
  pts=sorted(set(proj(v) for v in vv))
  def half(seq):
   hh=[]
   for pt in seq:
    while len(hh)>1 and ((hh[-1][0]-hh[-2][0])*(pt[1]-hh[-2][1])-(hh[-1][1]-hh[-2][1])*(pt[0]-hh[-2][0]))<=.001:hh.pop()
    hh.append(pt)
   return hh[:-1]
  path=half(pts)+half(pts[::-1]);return '<path d="M'+' L'.join(f'{x:.2f} {y:.2f}' for x,y in path)+'Z" fill="'+base+'" stroke="'+INK+'" stroke-width="'+str(w*B)+'" stroke-linejoin="round"/>'

 shapes=[]
 # Painter order comes from the same world-local points for every octant.
 def add(priority,val):shapes.append((priority,val))
 def mean_depth(vv):return sum(d(v)-.31*tilted(v)[1] for v in vv)/len(vv)
 def body(name,xc,zc,hw,hz,y0,y1,b,base,brighter,darker,top,mode):
  group_start=len(shapes);loop=[(-hw+b,-hz), (hw-b,-hz), (hw,-hz+b),(hw,hz-b),(hw-b,hz),(-hw+b,hz),(-hw,hz-b),(-hw,-hz+b)]
  # Sides tuck in at the bottom, upper flaps have more stand-off than hips.
  rings=[]
  for t in (0,1):
   ring=[]
   for ix,(x,z) in enumerate(loop):
    n=.88 if t else 1.;m=.88 if t else 1.
    sag=((1.1 if ix in (4,5) else 0)+(.55 if ix in (6,7) else 0)) if t else (0 if mode=='roll' else -.85 if ix in (0,1) else .3 if ix in (4,5) else 0)
    ring.append((xc+x*n,(y1 if t else y0)+sag,zc+z*m))
   rings.append(ring)
  topface=rings[0];cap_score=mean_depth(topface)
  bulge=1.13 if mode=='main' else 1.06
  med=[(xc+(q[0]-xc)*bulge,y0+(y1-y0)*.66,zc+(q[2]-zc)*(1.13 if mode=='main' else 1.05)) for q in topface]
  for ix in range(8):
   ix2=(ix+1)%8
   a1,b1=topface[ix],topface[ix2];a2,b2=rings[1][ix],rings[1][ix2]
   dx=b1[0]-a1[0];dz=b1[2]-a1[2];vx=dz;vz=-dx
   if vx*c-vz*pc*s+.31*vz*ps<-.015:continue
   am,bm=med[ix],med[ix2];vv=[a1,b1,bm,b2,a2,am];light=(vx*(-.6*s-.35*c)+vz*(-.60*c+.35*s))/max(.001,math.hypot(vx,vz))
   tone=brighter if light>.55 else darker if light<-.30 else base
   z=mark(vv,tone,.38,'#515a40')
   def pt(u,v):
    aa,bb,cc,dd,q=(a1,b1,am,bm,v/.66) if v<=.66 else (am,bm,a2,b2,(v-.66)/.34)
    return tuple((aa[k]*(1-u)+bb[k]*u)*(1-q)+(cc[k]*(1-u)+dd[k]*u)*q for k in range(3))
   def patch(coords,col,stroke=0,edge=INK):return mark([pt(u,v) for u,v in coords],col,stroke,edge)
   def ll(coords,width,col):return line([pt(u,v) for u,v in coords],width,col)
   if mode=='main':
    if ix==4:
     z+=patch([(.005,.04),(.13,.006),(.47,.032),(.78,.005),(.99,.059),(.95,.33),(.84,.392),(.67,.411),(.45,.487),(.25,.409),(.08,.422),(.03,.347)],'#999665',1.25)
     z+=patch([(.035,.075),(.17,.032),(.47,.069),(.78,.038),(.965,.079),(.88,.14),(.59,.12),(.39,.17),(.19,.132)],'#c4b585')
     z+=patch([(.07,.32),(.19,.36),(.33,.337),(.45,.387),(.66,.32),(.86,.302),(.79,.351),(.62,.365),(.46,.444),(.24,.385),(.12,.392)],'#73805a')
     z+=patch([(.075,.6),(.18,.52),(.36,.525),(.52,.497),(.68,.532),(.84,.504),(.945,.58),(.93,.8),(.85,.89),(.68,.93),(.43,.88),(.22,.945),(.09,.845)],'#808962',1.15)
     z+=patch([(.10,.60),(.22,.544),(.37,.552),(.54,.526),(.67,.558),(.83,.534),(.89,.584),(.73,.606),(.54,.577),(.35,.618),(.17,.63)],'#abac7c')
     z+=ll([(.09,.70),(.18,.68),(.44,.693),(.53,.67)],.75,'#adad7c')
     z+=patch([(.13,.84),(.19,.75),(.29,.718),(.24,.76),(.21,.81)],'#a5a075')
     z+=ll([(.79,.84),(.87,.75)],.8,'#525e43')
     for u in (.29,.70):
      z+=patch([(u-.039,.035),(u+.05,.025),(u+.036,.38),(u+.061,.50),(u+.038,.61),(u-.045,.615),(u-.066,.482),(u-.047,.35)],'#565d42',.97)
      z+=patch([(u-.007,.05),(u+.013,.04),(u+.011,.31),(u-.014,.34)],'#a89e6c')
      z+=patch([(u-.058,.35),(u+.049,.33),(u+.055,.444),(u-.061,.453)],'#c4a26a',1.)
      z+=ll([(u-.02,.372),(u+.018,.367)],.62,'#ebcb91')
     z+=ll([(.55,.79),(.62,.75),(.67,.75)],.7,'#b3a87c')
     if kind=='medical':
      z+=patch([(.36,.565),(.64,.565),(.64,.82),(.36,.82)],'#ded4ad',.85)
      z+=patch([(.46,.59),(.54,.59),(.54,.655),(.60,.655),(.60,.725),(.54,.725),(.54,.79),(.46,.79),(.46,.725),(.40,.725),(.40,.655),(.46,.655)],'#9b5541',.3)
     elif kind=='survey':
      z+=patch([(.36,.565),(.64,.565),(.64,.82),(.36,.82)],'#c4c6a9',.85)
      z+=patch([(.50,.59),(.58,.69),(.50,.79),(.42,.69)],'#6a7868',.6)
      z+=ll([(.50,.61),(.50,.77)],1.0,'#e1ddc2')
     elif kind=='repair':
      z+=patch([(.36,.565),(.64,.565),(.64,.82),(.36,.82)],'#c6a575',.85)
      z+=patch([(.40,.70),(.55,.59),(.59,.62),(.53,.67),(.60,.71),(.56,.76),(.49,.72),(.43,.78)],'#51473a',.6)
     elif kind=='screen':
      z+=patch([(.36,.565),(.64,.565),(.64,.82),(.36,.82)],'#b9b579',.85)
      z+=patch([(.5,.59),(.59,.64),(.56,.74),(.5,.79),(.44,.74),(.41,.64)],'#5d6452',.55)
      z+=ll([(.45,.66),(.5,.71),(.56,.65)],.85,'#d7cfa0')
     elif kind=='courier':
      z+=patch([(.32,.54),(.67,.54),(.67,.82),(.32,.82)],'#cdbc8e',.9)
      z+=patch([(.37,.58),(.56,.58),(.62,.64),(.62,.77),(.37,.77)],'#ede0b6',.55)
      z+=ll([(.41,.64),(.58,.64)],.7,'#72694a')
      z+=ll([(.41,.69),(.58,.69)],.7,'#72694a')
     elif kind=='supply':
      z+=patch([(.36,.56),(.64,.56),(.64,.72),(.36,.72)],'#b9ab75',.80)
      z+=ll([(.40,.60),(.59,.60)],1.2,'#5a6145')
      z+=ll([(.40,.66),(.59,.66)],1.2,'#5a6145')
    elif ix in (2,6):
     z+=patch([(.06,.099),(.27,.055),(.63,.17),(.91,.12),(.85,.23),(.39,.20)],top)
     z+=ll([(.10,.72),(.29,.64),(.41,.64)],1.,'#384c39')
   elif mode=='pouch' and ix in (2,4,6,0):
    z+=patch([(.04,.095),(.44,.035),(.93,.09),(.86,.41),(.49,.50),(.12,.40)],'#ad9e69',1.2)
    z+=ll([(.20,.15),(.47,.10),(.72,.14)],.85,'#c7b986')
    z+=patch([(.42,.36),(.61,.33),(.62,.55),(.44,.59)],'#4f5941',.8)
   add(mean_depth(vv),z)
  z=mark(topface,top,.65,'#616747')
  if mode=='main':z+=mark([(xc-hw*.7,y0,zc-hz*.55),(xc+hw*.3,y0,zc-hz*.76),(xc+hw*.68,y0,zc-hz*.38),(xc-hw*.15,y0,zc-hz*.17)],'#c0b785')
  add(cap_score+.04,z)
  ordered=sorted(shapes[group_start:],key=lambda v:v[0]);del shapes[group_start:]
  hull=silhouette(rings[0]+med+rings[1],base,2.95 if mode=='main' else 2.12)
  add(mean_depth(rings[0]+rings[1]),hull+''.join(v for _,v in ordered))
 # Packs share the five big visual values of existing soldier props: ink, olive shade, canvas, wheat light and one bronze clasp.
 body('bag',0,23.5,19.,12.4,6.,45.,5.6,'#74784e','#a09b69','#566348','#c0ad78','main')
 body('left zip',-18.2,22.,4.7,7.3,18.3,38.,2.2,'#766f4c','#998660','#526049','#a79c70','pouch')
 body('right pouch',18.4,22.,4.9,6.6,21.8,42.,2.4,'#81926b','#9ca779','#5d7358','#afb185','pouch')
 roll_start=len(shapes)
 # A folded blanket, not a flat cylinder icon. Each end gets its own visible coiled fibre face.
 rx=5.8;rz=6.9;yc=3.0;zc=22.8;xx=24.6
 cross=[(-4.4,-5.7),(-1.0,-7.0),(3.8,-5.9),(5.9,-2.4),(5.0,3.8),(.9,6.9),(-3.9,5.9),(-5.9,1.0)]
 def sl(x,k,s=1.):
  dy,dz=cross[k%8];return (x,yc+dy*s,zc+dz*s)
 for k in range(8):
  a,b=cross[k],cross[(k+1)%8];my=(a[0]+b[0])/11.8;mz=(a[1]+b[1])/13.8
  if (mz*pc+my*ps)*(-s)-(my*pc-mz*ps)*.76<-.05:continue
  vv=[sl(-xx,k),sl(xx,k),sl(xx,k+1),sl(-xx,k+1)]
  shade=['#baad7e','#a59770','#857c5e','#777c59','#89916b','#b0af80','#ccc296','#d1c398'][k]
  strip=mark(vv,shade,0)
  def surface(X,t):
   a=sl(X,k);b=sl(X,k+1);return tuple(a[i]*(1-t)+b[i]*t for i in range(3))
  for X in (-11.6,11.3):
   strip+=mark([surface(X-1.6,0),surface(X+1.8,0),surface(X+1.8,1),surface(X-1.6,1)],'#556249',.34)
  if k in (0,6,7):strip+=line([surface(-7,.37),surface(1.7,.28),surface(5.1,.35)],.7,'#e4d4a0')
  add(mean_depth(vv)+.8,strip)
 for sign in (-1,1):
  if sign*c<-.04:continue
  face=[sl(sign*xx,k) for k in range(8)]
  v=mark(face,'#ad9c72' if sign*c>.2 else '#918461',1.12)
  v+=line([(sign*xx,yc-2.8,zc-3.5),(sign*xx,yc+2.6,zc-3.8),(sign*xx,yc+3.1,zc+.8),(sign*xx,yc+.3,zc+3.6),(sign*xx,yc-2.5,zc+1.9),(sign*xx,yc-.8,zc-.2)],1.35,'#535c43')
  add(mean_depth(face)+1.,v)
 roll_parts=sorted(shapes[roll_start:],key=lambda it:it[0]);del shapes[roll_start:]
 roll=silhouette([sl(sign*xx,k) for k in range(8) for sign in (-1,1)],'#9b8c68',2.52)+''.join(v for _,v in roll_parts)
 # A single angled reed-like silhouette and a small cream tip: a visual identifier borrowed from the established radio pack.
 pole=[(-20.,12.,24.),(-23.,-2.,26.),(-29.5,-17.,30.)]
 if kind=='radio':add(mean_depth(pole)-1.0,line(pole,3.3,INK)+line(pole,1.55,'#848b72')+line([(-29.3,-16.8,30.),(-28.5,-15.1,29.8)],2.3,'#d7c798'))
 # Shoulder loops are painted as separate geometry so a front-facing torso hides the bag but not the attached webbing.
 straps=[]
 for side in (-1,1):
  X=side*16.5
  vv=[(X,-.2,12.),(X+side*.4,-3.3,3.),(X+side*.8,-2.2,-4.),(X+side*1.0,1.,-8.8),(X+side*1.2,9.,-10.7),(X+side*1.2,16.,-9.0)]
  # End at armhole rather than stripe straight down the sternum; backs use only upper arc touching the roll.
  if s<-.18:vv=vv[:4]
  if s<-.92:vv=vv[:3]
  if abs(c)>.90 and side*c<0:vv=vv[:2]
  thick=2.15
  A=[(x-thick,y,z) for x,y,z in vv];B1=[(x+thick,y,z) for x,y,z in vv[::-1]]
  v=mark(A+B1,'#778563',1.45)+line([(e[0]-.7,e[1]-.25,e[2]) for e in vv[:min(4,len(vv))]],.82,'#d4c393')
  straps.append((mean_depth(vv),v))
 main=''.join(v for _,v in sorted(shapes,key=lambda it:it[0]))+roll
 if kind=='screen':
  for old,new in {'#74784e':'#656742','#a09b69':'#96945f','#566348':'#494e38','#999665':'#92905d','#73805a':'#676e4c','#808962':'#7b8058','#81926b':'#80875a','#5d7358':'#536042'}.items():main=main.replace(old,new)
 if kind=='courier':
  for old,new in {'#74784e':'#8b8064','#a09b69':'#b1a17f','#566348':'#5f5e49','#999665':'#a79a79','#73805a':'#82755a','#808962':'#a19677','#81926b':'#9d876f','#5d7358':'#75694f'}.items():main=main.replace(old,new)
 if kind=='survey':
  for old,new in {'#74784e':'#647b68','#a09b69':'#91a18a','#566348':'#425d4e','#999665':'#89997e','#73805a':'#6a886e','#808962':'#829d83','#81926b':'#759a93','#5d7358':'#4c7067'}.items():main=main.replace(old,new)
 if kind=='repair':
  for old,new in {'#74784e':'#8c704a','#a09b69':'#b29a6c','#566348':'#63583e','#999665':'#b09a6b','#73805a':'#91784d','#808962':'#a48b5d','#81926b':'#9f865c','#5d7358':'#756143'}.items():main=main.replace(old,new)
 if kind=='medical':
  for old,new in {'#74784e':'#8c7961','#a09b69':'#b0a182','#566348':'#625c4e','#999665':'#9e8d6f','#73805a':'#82755a','#808962':'#93836b','#81926b':'#9f8c71','#5d7358':'#75694f'}.items():main=main.replace(old,new)
 return main,''.join(v for _,v in sorted(straps,key=lambda it:it[0]))
# Rear three-quarter torso artwork uses its broad back face to the left
# (octant 5) or right (octant 7) of the ridge. Match that approved painted
# camera convention: choose the matching projected fabric face, translate
# only around the authored back-contact point; the shoulder loops stay
# in their character-native locations. Side/front and full rear are unchanged.
def fitted_uv(i,kind="radio"):
 body,webbing=uv(i,kind=kind)
 if i in (5,7):
  body,_=uv(12-i,kind=kind)
  x=2*(-23.5*math.cos(i*math.pi/4)*B)
  body=f'<g transform="translate({x:.4f} 0)">'+body+'</g>'
 return body,webbing
if __name__=="__main__":
 cell=128;rows=[]
 for i in range(8):
  a,b=fitted_uv(i);rows.append(f'<g transform="translate({cell*i} 0)">{a}</g><g transform="translate({cell*i} {cell})">{b}</g>')
 out=R/'assets/stratagems/supply_flight/wear_radio_turnaround.svg';out.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{8*cell}" height="{2*cell}" viewBox="0 0 {8*cell} {2*cell}">'+''.join(rows)+'</svg>\n')

 # In the hand, every octant uses precisely the same geometry and center as on the shoulder.
 # This lets one image go behind the shoulder plane without a moving cross-dissolve.
 cell_w,cell_h=240,220
 all_loose=[]
 for i in range(8):
  theta=i*math.pi/4;c=math.cos(theta);sn=math.sin(theta)
  pivot=(O[0]-23.5*c*B,O[1]+(23.*.96-23.5*sn*.36)*B)
  geom,_=fitted_uv(i)
  all_loose.append(f'<g transform="translate({cell_w*i+cell_w/2-pivot[0]:.4f} {cell_h/2-pivot[1]:.4f})">{geom}</g>')
 loose=R/'assets/stratagems/supply_flight/field_canvas_pack_turnaround.svg'
 loose.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{8*cell_w}" height="{cell_h}" viewBox="0 0 {8*cell_w} {cell_h}">'+''.join(all_loose)+'</svg>\n')
