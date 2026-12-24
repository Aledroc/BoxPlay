"""Author articulated vectors from the exact approved hero/enemy sheets.
Every source pixel belongs to ONE anatomical layer, no glove appears on a
thigh, no duplicated shoulder/head pieces. A complete artist-drawn hidden
surface sits behind each exposed contour so limbs stay intact when moving.
Native SVG masters + 2x packed sprites, eight views, existing game sizes.
Queen is a separately approved boss and is intentionally excluded.
"""
from pathlib import Path
import gzip,io,json,math,sys,re
from dataclasses import dataclass
import numpy as np
import vtracer,cairosvg
from PIL import Image,ImageDraw
from render_hd_boxhead_sheets import _parse_tres_cells
import rebuild_reference_rigs as rig
R=Path(__file__).resolve().parents[1];A=R/'assets';O=A/'characters/skeletons';V=R/'art_source/reference_parts';SRC=R.parent/'recovered_art'
PARTS=rig.PARTS;INK='#10130d';CREAM='#efd7a7'
# Original named references. Rectangles here select an entire single actor
# from a multi-character sheet; anatomical masks below then partition it.
HERO_RECTS={
 'boxhead':(174,8,398,495),'gijoe':(621,12,890,495),'bond':(1116,12,1356,496),'swat':(171,519,417,1010),'bambo':(649,520,894,1010),'chief':(1117,520,1366,1010),
 'boykisser':(140,7,351,489),'gordon':(488,16,704,488),'mando':(821,14,1067,488),'deadpool':(1204,18,1424,489),'rambo':(114,521,353,1010),'robocop':(481,524,709,1011),'kratos':(837,524,1071,1011),'leon':(1201,524,1426,1011)}
ENEMY_RECTS={'zombie':(109,4,281,393),'devil':(449,3,717,392),'runner':(854,19,1051,394),'screamer':(85,423,309,779),'spitter':(440,434,695,779),'swamper':(798,414,1140,781),'bomber':(35,796,279,1270),'tank':(317,806,728,1271)}
@dataclass
class Cfg:
    head:tuple=(.12,.91,.365) # left, right, bottom of actual head
    neck:tuple=(.53,.353)
    shoulder:tuple=(.18,.86,.385,.375) # near x, far x, near y, far y
    elbow:tuple=(.515,.50)
    wrist:tuple=(.645,.625)
    handend:tuple=(.728,.711)
    hip:tuple=(.36,.66,.650,.635)
    knee:tuple=(.785,.766)
    ankle:tuple=(.888,.865)
    armw:tuple=(.31,.24)
    legw:tuple=(.32,.30)
    footsplit:float=.58
    backhead:str='#3b3e2d'
    backbody:str='#4d5635'
    H:float=200.0
    pack:bool=False
# Landmarks follow the *distinct* approved costume proportions. Arms are
# named by anatomical screen side in the SE source, swapped for SW.
C={
 'boxhead':Cfg(head=(.11,.86,.356),neck=(.52,.343),shoulder=(.19,.86,.38,.37),backhead='#b88d55',backbody='#52603a'),
 'gijoe':Cfg(head=(.23,.90,.38),neck=(.58,.357),shoulder=(.24,.90,.38,.37),hip=(.43,.68,.65,.63),armw=(.33,.25),footsplit=.65,backhead='#191b17',backbody='#191b16',pack=True),
 'bond':Cfg(head=(.12,.86,.366),neck=(.53,.351),shoulder=(.18,.85,.39,.375),backhead='#24241e',backbody='#252620'),
 'swat':Cfg(head=(.12,.83,.395),neck=(.53,.375),shoulder=(.18,.85,.36,.39),elbow=(.53,.51),wrist=(.655,.638),handend=(.735,.705),hip=(.36,.65,.68,.66),knee=(.805,.78),ankle=(.89,.865),armw=(.34,.26),backhead='#4e5e37',backbody='#4d5a35'),
 'bambo':Cfg(head=(.14,.86,.365),neck=(.53,.35),shoulder=(.17,.85,.38,.38),backhead='#4d3424',backbody='#262821'),
 'chief':Cfg(head=(.15,.85,.38),neck=(.53,.355),shoulder=(.16,.85,.38,.38),armw=(.35,.27),backhead='#56613a',backbody='#56623c'),
 'boykisser':Cfg(head=(.0,1.0,.38),neck=(.527,.367),shoulder=(.213,.85,.38,.38),elbow=(.495,.489),wrist=(.625,.60),handend=(.716,.69),hip=(.346,.635,.65,.635),knee=(.77,.75),ankle=(.85,.83),armw=(.34,.25),backhead='#f5ecd4',backbody='#efe3c9'),
 'gordon':Cfg(head=(.13,.94,.36),neck=(.56,.35),shoulder=(.18,.88,.38,.375),armw=(.33,.25),backhead='#512f21',backbody='#b86d29'),
 'mando':Cfg(head=(.20,.89,.37),neck=(.55,.355),shoulder=(.25,.87,.38,.37),hip=(.43,.68,.65,.63),armw=(.33,.25),footsplit=.63,backhead='#5d5f55',backbody='#4d5937',pack=True),
 'deadpool':Cfg(head=(.11,.87,.37),neck=(.53,.36),shoulder=(.17,.86,.39,.38),armw=(.34,.25),backhead='#963c30',backbody='#92352c'),
 'rambo':Cfg(head=(.02,.96,.36),neck=(.55,.35),shoulder=(.19,.86,.39,.38),armw=(.35,.26),backhead='#453022',backbody='#59603b'),
 'robocop':Cfg(head=(.15,.89,.342),neck=(.56,.34),shoulder=(.18,.85,.36,.35),armw=(.36,.25),hip=(.36,.67,.64,.62),backhead='#8f9388',backbody='#82877d'),
 'kratos':Cfg(head=(.16,.90,.36),neck=(.55,.35),shoulder=(.15,.86,.38,.37),armw=(.35,.26),backhead='#d8bea1',backbody='#d6b69b'),
 'leon':Cfg(head=(.14,.92,.35),neck=(.55,.34),shoulder=(.18,.87,.38,.37),backhead='#93683b',backbody='#34372e'),
 'zombie':Cfg(head=(.0,1.0,.355),neck=(.53,.353),shoulder=(.25,.81,.38,.37),elbow=(.50,.49),wrist=(.66,.645),handend=(.80,.75),hip=(.36,.67,.60,.59),knee=(.777,.75),ankle=(.875,.85),armw=(.35,.28),backhead='#666844',backbody='#59613e'),
 'devil':Cfg(head=(.18,.91,.36),neck=(.57,.31),shoulder=(.18,.87,.31,.32),elbow=(.52,.50),wrist=(.685,.665),handend=(.81,.80),hip=(.38,.68,.66,.64),knee=(.80,.78),ankle=(.89,.87),armw=(.38,.32),legw=(.33,.31),backhead='#7e3327',backbody='#863b2a',H=253),
 'runner':Cfg(head=(.28,.97,.30),neck=(.62,.28),shoulder=(.28,.84,.34,.33),elbow=(.54,.53),wrist=(.705,.685),handend=(.86,.80),hip=(.42,.66,.56,.54),knee=(.73,.72),ankle=(.895,.86),armw=(.23,.19),legw=(.23,.22),footsplit=.57,backhead='#5e6143',backbody='#a6aa79',H=172),
 'screamer':Cfg(head=(.33,.98,.37),neck=(.68,.34),shoulder=(.32,.84,.37,.36),elbow=(.53,.54),wrist=(.74,.72),handend=(.86,.84),hip=(.45,.7,.67,.645),knee=(.81,.79),ankle=(.90,.87),armw=(.30,.23),legw=(.30,.26),footsplit=.64,backhead='#6c7051',backbody='#686445',H=195,pack=True),
 'spitter':Cfg(head=(.49,1.0,.40),neck=(.66,.34),shoulder=(.25,.86,.36,.37),elbow=(.56,.57),wrist=(.75,.75),handend=(.89,.86),hip=(.35,.70,.70,.69),knee=(.83,.82),ankle=(.90,.88),armw=(.35,.27),legw=(.34,.29),footsplit=.62,backhead='#646b45',backbody='#666a47',H=180,pack=True),
 'swamper':Cfg(head=(.31,.91,.32),neck=(.58,.30),shoulder=(.19,.87,.31,.33),elbow=(.50,.54),wrist=(.68,.71),handend=(.82,.81),hip=(.36,.70,.74,.72),knee=(.85,.83),ankle=(.91,.90),armw=(.36,.29),legw=(.35,.34),footsplit=.60,backhead='#69783b',backbody='#647244',H=206,pack=True),
 'bomber':Cfg(head=(.43,.97,.32),neck=(.65,.31),shoulder=(.40,.86,.34,.36),elbow=(.51,.51),wrist=(.69,.67),handend=(.81,.79),hip=(.49,.72,.65,.63),knee=(.79,.77),ankle=(.88,.86),armw=(.29,.21),legw=(.28,.24),footsplit=.66,backhead='#62684b',backbody='#5e6042',H=200,pack=True),
 'tank':Cfg(head=(.40,.68,.25),neck=(.55,.24),shoulder=(.23,.82,.22,.24),elbow=(.43,.42),wrist=(.62,.62),handend=(.78,.76),hip=(.39,.69,.65,.63),knee=(.79,.77),ankle=(.89,.87),armw=(.37,.32),legw=(.31,.29),footsplit=.59,backhead='#62664d',backbody='#4b5437',H=258,pack=True),
}

def poly(d,fill,stroke=INK,w=5):return f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def rgbhex(v):return '#%02x%02x%02x'%tuple(int(x) for x in v)
def colscale(c,k):return '#%02x%02x%02x'%tuple(max(0,min(255,round(int(c[i:i+2],16)*k))) for i in [1,3,5])

def anchors(c,w,h):
 def px(v):return (v[0]*w,v[1]*h)
 j={'torso':px(c.neck),'head':px(c.neck),'pelvis':px((c.neck[0],(c.hip[2]+c.hip[3])*.5))}
 for i,l in enumerate(('left','right')):
  x=c.shoulder[i];sy=c.shoulder[2+i];hx=c.hip[i];hy=c.hip[2+i]
  j['upper_arm_'+l]=px((x,sy));j['forearm_'+l]=px((x,c.elbow[i]));j['hand_'+l]=px((x,c.wrist[i]))
  j['thigh_'+l]=px((hx,hy));j['shin_'+l]=px((hx,c.knee[i]));j['foot_'+l]=px((hx,c.ankle[i]))
 return j

def align_joint_landmarks(a,idx,j):
 """Use the real contour crossing at each joint, including bent arms.
 A straight vertical template cannot articulate the very long Runner arm
 or bulky Tank, so each actual elbow/wrist/knee has its own x coordinate.
 """
 h,w=a.shape[:2];res=dict(j)
 parent={'forearm_left':'upper_arm_left','forearm_right':'upper_arm_right','hand_left':'forearm_left','hand_right':'forearm_right','shin_left':'thigh_left','shin_right':'thigh_right','foot_left':'shin_left','foot_right':'shin_right'}
 for n in [x for x in PARTS if x.startswith(('upper_arm_','forearm_','hand_','thigh_','shin_','foot_'))]:
  x,y=j[n];mask=(idx==PARTS.index(n));prev=parent.get(n)
  if prev:mask|=(idx==PARTS.index(prev))
  ys,xs=np.where(mask)
  if not len(xs):continue
  # Cross section at the authored joint seam. Restrict to a neighborhood
  # around the corresponding limb to avoid backpack or opposite arm.
  for tol in (max(4,h*.016),max(6,h*.035),max(10,h*.06)):
   near=(np.abs(ys-y)<=tol)&(np.abs(xs-x)<=w*.24)
   if np.count_nonzero(near)>=3:
    xx=float(np.median(xs[near]));res[n]=(xx,y);break
 return res

def partition(src,c):
 a=np.array(src);h,w=a.shape[:2];U,VV=np.meshgrid(np.arange(w)/w,np.arange(h)/h);alpha=a[:,:,3]>95;idx=np.full((h,w),-1,dtype=np.int16)
 def claim(n,cond):idx[(idx<0)&alpha&cond]=PARTS.index(n)
 def zone(x0,x1,y0,y1):return (U>=x0)&(U<=x1)&(VV>=y0)&(VV<=y1)
 # Keep the actual helmet/cat ears/hair/horns on the head, not arm pads.
 hx0,hx1,hy=c.head
 claim('head',zone(hx0,hx1,0,hy) | (VV<hy*.67))
 # Foreground near arm. Distal gloves have priority over the body/pants.
 sx=c.shoulder[0];sw=c.armw[0];sy=c.shoulder[2]
 claim('hand_left',zone(sx-sw*.53,sx+sw*.51,c.wrist[0]-.018,c.handend[0]))
 sx2=c.shoulder[1];sw2=c.armw[1];sy2=c.shoulder[3]
 claim('hand_right',zone(sx2-sw2*.39,sx2+sw2*.56,c.wrist[1]-.015,c.handend[1]))
 claim('forearm_left',zone(sx-sw*.54,sx+sw*.50,c.elbow[0]-.016,c.wrist[0]+.015))
 claim('upper_arm_left',zone(sx-sw*.55,sx+sw*.58,sy-.04,c.elbow[0]+.025))
 # Torso, pelvis and any real backpack/cape/tumour belong to the body,
 # never to a swinging distal limb. Far limbs are claimed after torso.
 left_edge=sx+sw*.43;right_edge=sx2-sw2*.33
 claim('torso',zone(left_edge,right_edge,hy-.04,min(c.hip[2],c.hip[3])+.015))
 claim('forearm_right',zone(sx2-sw2*.50,sx2+sw2*.56,c.elbow[1]-.018,c.wrist[1]+.016))
 claim('upper_arm_right',zone(sx2-sw2*.50,sx2+sw2*.55,sy2-.04,c.elbow[1]+.025))
 claim('pelvis',zone(c.hip[0]-.16,c.hip[1]+.15,min(c.hip[2],c.hip[3])-.017,max(c.hip[2],c.hip[3])+.045))
 # Follow the darkest boot separation around the expected inner line. The
 # visible skin material is never copied from the neighbouring boot.
 split=c.footsplit
 lx=max(0,int((split-.045)*w));rx=min(w,int((split+.045)*w)+1);top=int(min(c.ankle)*h);region=a[top:,lx:rx];al=region[:,:,3]>100
 if rx>lx and al.any():
  scores=np.sum(np.where(al,np.mean(region[:,:,:3],axis=2),0),axis=0)/np.maximum(1,al.sum(axis=0));split=(lx+int(np.argmin(scores)))/w
 claim('foot_left',(U<=split)&(VV>=c.ankle[0]-.015));claim('foot_right',(U>split)&(VV>=c.ankle[1]-.015))
 claim('shin_left',(U<=split)&(VV>=c.knee[0]-.015));claim('shin_right',(U>split)&(VV>=c.knee[1]-.015))
 claim('thigh_left',(U<=split)&(VV>=c.hip[2]-.01));claim('thigh_right',(U>split)&(VV>=c.hip[3]-.01))
 # Remaining alpha is material of the same original silhouette: bulky
 # armour, cape/pack, stray contour edges. Assign exactly once using body
 # topology and nearest real joint, preserving the whole approved shape.
 claim('head',(VV<hy-.012))
 if c.pack:claim('torso',(VV<max(c.hip[2],c.hip[3])+.10)&(U<sx-sw*.38))
 claim('torso',(VV<min(c.hip[2],c.hip[3])+.018)&(U>=left_edge-.025)&(U<=right_edge+.025))
 j=anchors(c,w,h);names=[(n,j[n]) for n in PARTS if n not in ('head','pelvis')];rest=(idx<0)&alpha
 if rest.any():
  ys,xs=np.where(rest);best=np.full(len(xs),np.inf);choice=np.zeros(len(xs),dtype=np.int16)
  for n,(x,y) in names:
   # Distance to segment midpoints, not only parent socket.
   child={'upper_arm_left':'forearm_left','upper_arm_right':'forearm_right','forearm_left':'hand_left','forearm_right':'hand_right','thigh_left':'shin_left','thigh_right':'shin_right','shin_left':'foot_left','shin_right':'foot_right'}.get(n)
   if child:x=(x+j[child][0])*.5;y=(y+j[child][1])*.5
   elif n=='torso':y+=h*.13
   elif n.startswith('hand'):y+=h*.045
   elif n.startswith('foot'):y+=h*.055
   d=((xs-x)/w)**2+((ys-y)/h)**2*2
   win=d<best;best[win]=d[win];choice[win]=PARTS.index(n)
  idx[ys,xs]=choice
 assert not np.any((idx<0)&alpha)
 return a,idx,align_joint_landmarks(a,idx,j)

def visible_trace(a,mask,bbox):
 x0,y0,x1,y1=bbox;h=y1-y0;w=x1-x0
 out=np.zeros((h,w,4),dtype=np.uint8)
 sx0=max(0,x0);sy0=max(0,y0);sx1=min(a.shape[1],x1);sy1=min(a.shape[0],y1)
 if sx1<=sx0 or sy1<=sy0:return ''
 sub=a[sy0:sy1,sx0:sx1].copy();m=mask[sy0:sy1,sx0:sx1];sub[~m]=0;sub[:,:,3]=np.where(m,255,0);out[sy0-y0:sy1-y0,sx0-x0:sx1-x0]=sub
 if not out[:,:,3].any():return ''
 conf=vtracer.Config(filter_speckle=2,color_precision=6,layer_difference=12,corner_threshold=52,length_threshold=2.3,path_precision=3)
 s=vtracer.convert_pixels(out.tobytes(),w,h,conf)
 return s[s.index('>',s.index('<svg'))+1:s.rindex('</svg>')]

def color_for(a,mask,fallback):
 rgb=a[mask,:3]
 if len(rgb):
  bright=rgb[np.mean(rgb,axis=1)>42]
  if len(bright):return rgbhex(np.median(bright,axis=0))
 return fallback

def hidden_path(n,j,child,side_width,fill):
 x,y=j;w=side_width;dark=colscale(fill,.70);light=colscale(fill,1.12)
 if n.startswith(('upper_arm_','forearm_','thigh_','shin_')):
  length=max(8,child[1]-y) if child else w*1.1
  # Occluded core hugs the original limb; short chamfered sockets join
  # at real joints without protruding rectangular patches while walking.
  # The width is deliberately narrower than the exposed silhouette.
  q=.29 if n.endswith('left') else .34
  return poly(f'M{x-w*q*.78} {y-5} L{x+w*q*.75} {y-5} L{x+w*q} {y+length*.16} L{x+w*q*.87} {y+length*.85} L{x+w*q*.63} {y+length+4} L{x-w*q*.65} {y+length+4} L{x-w*q*.92} {y+length*.82} L{x-w*q} {y+length*.17}Z',fill,INK,2.4)+poly(f'M{x-w*q*.75} {y+2} L{x-w*q*.22} {y+4} L{x-w*q*.16} {y+length} L{x-w*q*.61} {y+length-2}Z',dark,'none',0)
 if n.startswith('hand_') or n.startswith('foot_'):
  return poly(f'M{x-w*.19} {y-w*.08} L{x+w*.20} {y-w*.08} L{x+w*.19} {y+w*.16} L{x-w*.18} {y+w*.16}Z',fill,'none',0)
 return ''

def mirror_name(n):return n[:-5]+'_right' if n.endswith('_left') else n[:-6]+'_left' if n.endswith('_right') else n

def project(svg,n,b,view,c,skin):
 """Cubical projection from the approved three-quarter front drawing.
 Rear views have newly drawn actual rear face/panel, never front eyes.
 """
 x0,y0,x1,y1=b;w=x1-x0;h=y1-y0
 if n not in ('head','torso'):return svg
 is_head=n=='head';base=.46 if is_head else .38
 split={'side':.69 if is_head else .55,'front':.14 if is_head else .18,'diagonal':base,'rear':base,'back':.15}.get(view,base)
 if view in ('rear','back'):
  # New rear-facing surface for the visible face plane. Keep the exact
  # original outer silhouette, ears, helmet, horns, shoulder/pack shape.
  if is_head:
   x=x0; y=y0;f=c.backhead;dark=colscale(f,.72);light=colscale(f,1.16)
   if skin=='boykisser':
    svg+=poly(f'M{x+w*.12} {y+h*.42} L{x+w*.86} {y+h*.40} L{x+w*.88} {y+h*.80} L{x+w*.52} {y+h*.92} L{x+w*.13} {y+h*.80}Z',f,'none',0)
    svg+=poly(f'M{x+w*.12} {y+h*.42} L{x+w*.23} {y+h*.45} L{x+w*.21} {y+h*.79} L{x+w*.12} {y+h*.80}Z',dark,'none',0)
   elif skin=='zombie':
    svg+=poly(f'M{x+w*.24} {y+h*.61} L{x+w*.78} {y+h*.47} L{x+w*.79} {y+h*.84} L{x+w*.56} {y+h*.96} L{x+w*.25} {y+h*.84}Z',f,INK,4)
    svg+=poly(f'M{x+w*.30} {y+h*.65} L{x+w*.43} {y+h*.61} L{x+w*.44} {y+h*.90} L{x+w*.30} {y+h*.84}Z',dark,'none',0)
   else:
    # Rear cube face with the original head/helmet outline and its palette.
    svg+=poly(f'M{x+w*.43} {y+h*.27} L{x+w*.89} {y+h*.17} L{x+w*.91} {y+h*.79} L{x+w*.46} {y+h*.93}Z',f,INK,5)
    svg+=poly(f'M{x+w*.46} {y+h*.34} L{x+w*.83} {y+h*.25}', 'none',light,4)
  else:
   x=x0;y=y0;f=c.backbody
   # Backpack/cape silhouette remains outside this central back panel.
   svg+=poly(f'M{x+w*.31} {y+h*.15} L{x+w*.79} {y+h*.14} L{x+w*.81} {y+h*.73} L{x+w*.40} {y+h*.88} L{x+w*.27} {y+h*.78}Z',f,INK,4)
   svg+=poly(f'M{x+w*.39} {y+h*.23} L{x+w*.73} {y+h*.21} M{x+w*.38} {y+h*.68} L{x+w*.72} {y+h*.64}', 'none',colscale(f,1.20),3)
 if abs(split-base)<.001:return svg
 sx=x0+w*base;dest=x0+w*split;l=split/base;r=(1-split)/(1-base)
 return f'<defs><clipPath id="planeL"><rect x="{x0-12}" y="{y0-12}" width="{sx-x0+12.4}" height="{h+24}"/></clipPath><clipPath id="planeR"><rect x="{sx-.4}" y="{y0-12}" width="{x1-sx+12.4}" height="{h+24}"/></clipPath></defs><g transform="translate({x0-x0*l} 0) scale({l} 1)"><g clip-path="url(#planeL)">{svg}</g></g><g transform="translate({dest-sx*r} 0) scale({r} 1)"><g clip-path="url(#planeR)">{svg}</g></g>'

from add_anatomical_hit_polygons import hit_polygon

def build(skin,meta,no_fallback=False):
 c=C[skin];region=(HERO_RECTS if skin in HERO_RECTS else ENEMY_RECTS)[skin]
 src_file='faithful-characters.png' if skin in list(HERO_RECTS)[:6] else '1000070850.png' if skin in HERO_RECTS else '1000070849.png'
 src=Image.open(SRC/src_file).convert('RGBA').crop(region);a,idx,j=partition(src,c);w,h=src.size;sc=c.H/h
 attr=meta['skins'][skin];ground=tuple(attr['ground']);orig_ground=(c.neck[0]*w,h-5)
 atlas=Image.new('RGBA',(2048,6144));x=4;y=4;row=0;views={}
 childmap={'upper_arm_left':'forearm_left','upper_arm_right':'forearm_right','forearm_left':'hand_left','forearm_right':'hand_right','thigh_left':'shin_left','thigh_right':'shin_right','shin_left':'foot_left','shin_right':'foot_right'}
 base_parts={}
 for n in PARTS:
  mask=idx==PARTS.index(n);ys,xs=np.where(mask);jx,jy=j[n];side=0 if n.endswith('left') else 1
  fullw=c.armw[side]*w*.89 if n.startswith(('upper_arm','forearm','hand')) else c.legw[side]*w*.89 if n.startswith(('thigh','shin','foot')) else w*.4
  ch=j.get(childmap.get(n,'empty'));length=(ch[1]-jy) if ch else 0
  bounds=(int(xs.min())-3,int(ys.min())-3,int(xs.max())+4,int(ys.max())+4) if len(xs) else (int(jx-fullw*.5),int(jy-4),int(jx+fullw*.5)+1,int(jy+max(8,fullw*.8)))
  if n.startswith(('upper_arm','forearm','hand','thigh','shin','foot')):
   bx,by,bx2,by2=bounds;ext_h=length+9 if ch else fullw*.9
   bounds=(min(bx,int(jx-fullw*.60-3)),min(by,int(jy-8)),max(bx2,int(jx+fullw*.69+3)),max(by2,int(jy+ext_h+4)))
  x0,y0,x1,y1=bounds;visible=visible_trace(a,mask,bounds)
  color=color_for(a,mask,c.backbody)
  # Source layers never overlap. Complete bone-facing surface fills any
  # hidden section; it is deliberately matte and belongs to this part.
  hidden=hidden_path(n,(jx,jy),ch,fullw,color)
  body=f'<g transform="translate({x0} {y0})">{visible}</g>'
  base_parts[n]=(bounds,body,hidden)
 for d,mirror,view in [(0,False,'side'),(1,False,'diagonal'),(2,False,'front'),(3,True,'diagonal'),(4,True,'side'),(5,True,'rear'),(6,False,'back'),(7,False,'rear')]:
  pdata={}
  for n in PARTS:
   b,base,hidden=base_parts[n];x0,y0,x1,y1=b;pxw=max(1,round((x1-x0)*sc*2));pxh=max(1,round((y1-y0)*sc*2));native=project(base,n,b,view,c,skin)
   if mirror:native=f'<g transform="translate({x0+x1} 0) scale(-1 1)">{native}</g>'
   svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="{pxw}" height="{pxh}" viewBox="{x0} {y0} {x1-x0} {y1-y0}">{native}</svg>'
   im=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode()))).convert('RGBA')
   if x+pxw+8>atlas.width:x=4;y+=row+8;row=0
   atlas.alpha_composite(im,(x,y));nm=mirror_name(n) if mirror else n;parent=rig.PARTS and ('root' if n=='torso' else 'torso' if n in ('head','pelvis','upper_arm_left','upper_arm_right','thigh_left','thigh_right') else n.replace('forearm_','upper_arm_') if n.startswith('forearm_') else n.replace('hand_','forearm_') if n.startswith('hand_') else n.replace('shin_','thigh_') if n.startswith('shin_') else n.replace('foot_','shin_'))
   parent_name=mirror_name(parent) if mirror else parent;jx,jy=j[n]
   pivot=((x1-jx if mirror else jx-x0)*sc,(jy-y0)*sc)
   if parent=='root':joint=(ground[0]+(jx-orig_ground[0])*sc*(-1 if mirror else 1),ground[1]+(jy-orig_ground[1])*sc)
   else:
    px,py=j[parent];joint=((jx-px)*sc*(-1 if mirror else 1),(jy-py)*sc)
   pdata[nm]={'rect':[x,y,pxw,pxh],'parent':parent_name,'joint':list(joint),'pivot':list(pivot),'hand':[pxw*.25-pivot[0],pxh*.30-pivot[1]],'hit_polygon':hit_polygon(im.getchannel('A'))}
   master=V/skin/f'direction_{d}_{nm}.svgz';master.parent.mkdir(parents=True,exist_ok=True)
   with gzip.open(master,'wt') as f:f.write(svg)
   x+=pxw+8;row=max(row,pxh)
   # Separate occluded material; the reference silhouette remains exact in
   # neutral stance. Runtime reveals the surface only during joint flex.
   if hidden:
    if mirror:hidden=f'<g transform="translate({x0+x1} 0) scale(-1 1)">{hidden}</g>'
    hs=f'<svg xmlns="http://www.w3.org/2000/svg" width="{pxw}" height="{pxh}" viewBox="{x0} {y0} {x1-x0} {y1-y0}">{hidden}</svg>'
    hi=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=hs.encode()))).convert('RGBA')
    if x+pxw+8>atlas.width:x=4;y+=row+8;row=0
    atlas.alpha_composite(hi,(x,y));pdata[nm]['hidden_rect']=[x,y,pxw,pxh]
    with gzip.open(V/skin/f'hidden_{d}_{nm}.svgz','wt') as f:f.write(hs)
    x+=pxw+8;row=max(row,pxh)
  views[str(d)]=pdata
 atlas=atlas.crop((0,0,2048,y+row+8));atlas.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(O/f'{skin}.png',optimize=True)
 attr.update({'directions':views,'pixel_scale':2,'body_width':w*.49*sc,'approved_ref':True})
 if not no_fallback:
  folder='enemies' if skin in ENEMY_RECTS and skin not in ('zombie','devil') else 'characters';png=A/folder/f'{skin}_sheet.png';tres=A/folder/f'{skin}_frames.tres';old=Image.open(png);cells=_parse_tres_cells(tres);sheet=Image.new('RGBA',old.size)
  for reg,anim,jj,num in cells:
   xx,yy,fw,fh=reg;state=anim.rsplit('_',2)[-2];di=int(anim.rsplit('_',1)[-1]);dead=state in ('dead','dying');di=di*2 if dead else di
   im=rig.fallback(views[str(di)],atlas,(fw,fh),'stand' if dead else state,di,jj/max(num,1))
   if dead:
    bb=im.getchannel('A').getbbox()
    if bb:
     cut=im.crop(bb);ang=90 if state=='dead' else 90*jj/max(1,num-1);cut=cut.rotate(ang,Image.Resampling.BICUBIC,expand=True);cut.thumbnail((fw-4,fh-4));im=Image.new('RGBA',(fw,fh));im.alpha_composite(cut,((fw-cut.width)//2,max(0,int(ground[1])-cut.height)))
   sheet.alpha_composite(im,(xx,yy))
  sheet.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(png,optimize=True)
 print(skin,src.size,'all source pixels assigned once; 8 x 15 separate vector parts',atlas.size,flush=True)

if __name__=='__main__':
 meta=json.loads((O/'index.json').read_text());meta['version']=5;selected={a for a in sys.argv[1:] if not a.startswith('--')};no_fallback='--rig-only' in sys.argv
 for skin in C:
  if selected and skin not in selected:continue
  build(skin,meta,no_fallback)
  (O/'index.json').write_text(json.dumps(meta,separators=(',',':')))
