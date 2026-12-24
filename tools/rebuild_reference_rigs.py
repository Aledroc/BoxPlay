"""15 independently drawn vector components, reference-based block anatomy.
Each is a genuine SVG path design; no cutout of a whole character."""
from pathlib import Path
import math,io,json,gzip,re,sys
from PIL import Image,ImageDraw
import cairosvg,vtracer,numpy as np
from render_hd_boxhead_sheets import _parse_tres_cells
ROOT=Path(__file__).resolve().parents[1]; A=ROOT/'assets'; V=ROOT/'art_source/skeletal'; O=A/'characters/skeletons';O.mkdir(parents=True,exist_ok=True)
V.mkdir(parents=True,exist_ok=True);(ROOT/'art_source/.gdignore').touch()
P={
'boxhead':('#555f36','#3c472d','#ecc18b','plain'),'gijoe':('#1e201a','#171813','#f4be38','visor'),'bond':('#232421','#1b1d18','#e5b97f','suit'),'swat':('#4e5936','#373c29','#bc4b36','armor'),'bambo':('#292b25','#24241c','#b75d3e','glasses'),'chief':('#546542','#343f2b','#dfba49','armor'),'gordon':('#925733','#3b3e31','#e5a450','glasses'),'mando':('#6a6d60','#343a32','#bdbdaf','mask'),'deadpool':('#973c31','#262622','#c2b9a2','redmask'),'rambo':('#4c5937','#353d29','#bc4c38','band'),'robocop':('#93998f','#39433b','#d9d3ba','robot'),'kratos':('#756047','#4b3b2b','#bf4234','pale'),'leon':('#43534b','#293b31','#ddad67','hair'),'boykisser':('#d7d4be','#454a40','#e7a3a1','cat'),
'zombie':('#465039','#2c3525','#9a9d67','zombie'),'runner':('#5b6343','#343b2a','#9b9f70','mutant'),'devil':('#863b2e','#332823','#de8150','devil'),'screamer':('#5e5137','#372e22','#b6a36b','scream'),'spitter':('#526b3e','#30392a','#a4ac6c','mutant'),'swamper':('#3a6051','#294439','#83a58a','mutant'),'bomber':('#765537','#3b3426','#b1854e','zombie'),'tank':('#596341','#333b29','#a9a16d','armor_mutant')}
ENEMY=set(['zombie','runner','devil','screamer','spitter','swamper','bomber','tank'])
INK='#0c0d0a'; CREAM='#ead4a6'
def rgb(c):return tuple(int(c[i:i+2],16) for i in (1,3,5))
def tone(c,k):return '#%02x%02x%02x'%tuple(max(0,min(255,round(x*k))) for x in rgb(c))
def S(d,f,stroke=INK,w=6):return f'<path d="{d}" fill="{f}" stroke="{stroke}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def L(d,c=CREAM,w=3):return S(d,'none',c,w)
def svg(skin,part,w,h,back=False,mirror=False,view="diagonal",limb=""):
 body,leg,accent,style=P[skin];enemy=skin in ENEMY
 flesh=('#9fa36d' if enemy else '#ecc18b')
 if skin=='boykisser':flesh='#f4eddd'
 if skin=='devil':flesh='#9c4939'
 if skin=='kratos':flesh='#e6d9c4'
 if skin=='robocop':flesh='#a3a897'
 if skin in ('deadpool','mando'):flesh=body
 if part=='head':
  armor=style in ('visor','armor','robot','mask','redmask','armor_mutant')
  c=body if armor else flesh
  if skin=='gijoe':c='#24241f'
  p=[S('M5 19 48 3 95 20 95 79 48 97 5 78Z',c,INK,6.8),S('M5 19 48 3 95 20 48 35Z',tone(c,1.23),INK,6),S('M5 19 48 35 48 97 5 78Z',tone(c,.76),INK,6),S('M48 35 95 20 95 79 48 97Z',c,INK,6)]
  p += [L('M12 73 24 63 M12 66 23 56 M12 59 22 49',CREAM,2.7),L('M12 19 48 7 87 21 49 31',CREAM,3.6)]
  if back:
   if not armor and skin!='boxhead' and not enemy and skin!='boykisser':p += [S('M5 21 47 42 96 25 96 77 47 95 5 76Z','#342c24',INK,5),S('M12 17 47 5 85 23 48 37Z','#684b32',INK,2)]
   else:p += [L('M54 55 86 43 M54 66 76 58',tone(c,1.4),3.0)]
  else:
   if style in ('visor','armor','robot','mask','armor_mutant'):
    p += [S('M54 48 92 33 92 63 54 78Z','#e7b334' if skin=='swat' else accent,INK,5)]
    if skin in ('mando','robocop'):p += [S('M72 45 83 41 83 77 72 81Z','#181c1b',INK,2)]
    if skin in ('chief','swat','gijoe'):p += [S('M28 15 46 7 75 20 53 29Z',accent if skin=='gijoe' else tone(body,.65),INK,2.8)]
   elif skin=='boykisser':
    p += [S('M8 22 15 1 36 15 49 16 70 3 89 13 96 24 48 43Z',flesh,INK,5),S('M15 7 29 15 16 18Z','#e7a3a1',INK,2),S('M70 10 84 15 72 21Z','#e7a3a1',INK,2),S('M58 57 64 54 64 67 58 70Z',INK,INK,1),S('M78 48 84 45 84 58 78 61Z',INK,INK,1),L('M67 71 72 72 76 67',INK,3),L('M54 77 60 74 M86 65 91 62','#e7a3a1',3)]
   else:
    if style in ('suit','glasses','hair','band','pale'):
     hair='#543625' if style in ('hair','glasses') else '#252420'
     p += [S('M4 20 47 3 96 24 96 43 48 59 48 72 31 60 31 37 4 31Z',hair,INK,4)]
     if style=='band':p += [S('M50 46 96 30 96 38 50 54Z',accent,INK,2)]
    if style=='glasses':p += [S('M50 58 69 51 69 65 50 72Z',INK,INK,2),S('M74 49 93 42 93 57 74 64Z',INK,INK,2),L('M78 58 89 47','#d15038',2.8)]
    else:p += [S('M58 54 68 51 68 65 58 68Z',INK,INK,1),S('M78 48 88 45 88 59 78 62Z',INK,INK,1)]
    if skin=='boxhead':p += [S('M30 13 53 6 76 16 52 24 52 40 42 44 42 23Z','#e9c89b','#8c633d',2.4)]
    if enemy:p += [S('M51 78 68 72 65 89 51 94Z','#6b4634',INK,2),L('M78 70 93 65',tone(flesh,.5),3.2)]
    if style=='scream':p += [S('M65 70 83 64 83 85 64 91Z','#382722',INK,3),L('M68 69 80 65','#e6e1bb',2)]
    if style=='devil':p += [S('M7 22 11 2 28 20Z','#cfa076',INK,4),S('M76 17 92 0 96 25Z','#cfa076',INK,4)]
    if style=='pale':p += [L('M74 31 76 50 69 82','#b74231',6)]
    if style=='redmask':p += [S('M50 51 70 44 70 74 50 80Z','#282522',INK,3),S('M75 41 95 34 95 63 75 69Z','#282522',INK,3),L('M56 59 66 55 M80 49 90 45','#f4e3c9',3.3)]
 elif part=='torso':
  p=[S('M5 18 26 3 82 8 95 22 95 82 30 98 5 87Z',body,INK,7),S('M5 18 26 3 82 8 95 22 31 35Z',tone(body,1.12),INK,4),S('M5 18 31 35 31 98 5 87Z',tone(body,.76),INK,5),S('M5 84 31 93 95 77 95 84 31 99 5 90Z',INK,INK,2)]
  if not back:
   if skin=='gijoe':p += [S('M45 29 83 20 83 31 70 35 70 91 56 94 56 39 45 43Z',accent,INK,3)]
   elif style=='suit':p += [S('M35 14 67 18 67 89 40 92Z','#d4c7a6',INK,2.8),S('M54 26 60 34 58 81 53 89 48 81 53 34Z',INK,INK,1),L('M35 17 24 31 38 47 27 58 M67 19 80 34 67 49 81 60',CREAM,2)]
   elif style in ('armor','robot','mask','armor_mutant'):p += [S('M36 28 86 21 89 57 38 64Z',tone(body,1.09),INK,3),S('M37 67 88 57 88 72 38 82Z',tone(body,.72),INK,3),S('M65 36 73 34 73 46 65 48Z',accent,INK,2),S('M77 33 85 31 85 43 77 45Z',accent,INK,2)]
   elif skin=='boxhead':p += [S('M63 32 84 27 84 47 63 52Z','#a48755',INK,3.5)]
   elif skin=='boykisser':p += [S('M42 13 53 17 61 12 70 18 58 28 48 25Z','#a22e35',INK,2)]
   elif style=='glasses':p += [S('M42 17 66 21 66 89 42 92Z','#a39f8e',INK,2),L('M41 20 31 32 41 46 M66 21 77 32 66 47',CREAM,3)]
   else:p += [S('M48 37 78 33 78 55 48 61Z',tone(body,.7),INK,2)]
   if enemy:p += [S('M54 70 65 58 75 70 59 86Z','#786245',INK,3)]
  else:p += [S('M31 19 80 20 85 70 35 79Z',tone(body,.72),INK,3),L('M40 27 73 29 M42 36 71 37',CREAM,2.4)]
 elif part=='pelvis':
  p=[S('M3 3 96 3 96 85 5 85Z',leg,INK,5)]
 elif part=='upper_arm':
  p=[S('M6 22 39 5 82 10 95 24 94 99 8 99Z',body,INK,7),S('M6 22 39 5 82 10 70 27 6 39Z',tone(body,1.36),INK,4),S('M6 39 29 42 29 99 8 99Z',tone(body,.68),INK,3)]
  if style in ('visor','armor','robot','mask','armor_mutant'):
   pad=accent if skin=='gijoe' or (skin=='swat' and limb=='left') else body
   p += [S('M3 16 28 2 88 8 98 21 97 63 73 73 4 63Z',pad,INK,7),S('M3 16 28 2 88 8 98 21 73 37Z',tone(pad,1.28),INK,5),S('M73 37 98 21 97 63 73 73Z',tone(pad,.64),INK,4)]
  else:p += [L('M9 63 25 53 M9 76 25 66 M9 89 25 79',CREAM,3.6)]
 elif part=='forearm':
  c=flesh if enemy and skin!='devil' else body
  p=[S('M8 1 92 1 97 86 92 94 8 98 3 86Z',c,INK,6),S('M8 1 29 1 29 95 8 98 3 86Z',tone(c,.68),INK,3)]
  if enemy:p += [S('M49 32 63 21 74 34 63 50 49 46Z',tone(flesh,.60),INK,2.8)]
  else:p += [L('M10 44 25 34 M10 60 25 50 M10 76 25 66',CREAM,3.6)]
 elif part=='hand':
  p=[S('M6 6 94 6 94 69 77 92 35 97 7 80Z',flesh,INK,7),S('M6 6 29 6 29 93 7 80Z',tone(flesh,.82),INK,2)]
 elif part in ('thigh','shin'):
  p=[S('M5 2 95 2 95 87 68 98 5 92Z',leg,INK,7),S('M5 2 31 2 31 94 5 92Z',tone(leg,.75),INK,3)]
  if part=='shin':p += [S('M6 68 94 62 95 87 68 98 5 92Z','#22251e',INK,4)]
 elif part=='foot':
  p=[S('M4 23 32 4 75 6 96 29 96 77 65 97 4 83Z','#20211c',INK,7),S('M4 23 32 4 75 6 96 29 64 48 4 42Z','#42453a',INK,5),S('M64 48 96 29 96 77 65 97Z','#151612',INK,4),S('M43 32 80 19 91 27 56 41Z',CREAM,INK,2),L('M9 54 29 43 M9 68 29 57 M9 82 29 71',CREAM,4.0)]
 else:raise ValueError(part)
 b=''.join(p)
 # Eight independently-rasterised directions. Piecewise affine projection
 # of the cubical side and front faces keeps face features on their plane.
 if part in ('head','torso'):
  old=48 if part=='head' else 31
  split={'front':14 if part=='head' else 12,'side':71 if part=='head' else 53,'diagonal':38 if part=='head' else 26,'rear':38 if part=='head' else 27}.get(view,old)
  scale_l=split/old;scale_r=(100-split)/(100-old)
  b=f'<defs><clipPath id="c-l"><rect x="-8" y="-8" width="{old+8.2}" height="116"/></clipPath><clipPath id="c-r"><rect x="{old-.2}" y="-8" width="{108-old}" height="116"/></clipPath></defs><g transform="scale({scale_l} 1)"><g clip-path="url(#c-l)">{b}</g></g><g transform="translate({split-old*scale_r} 0) scale({scale_r} 1)"><g clip-path="url(#c-r)">{b}</g></g>'
 if mirror:b='<g transform="translate(100 0) scale(-1 1)">'+b+'</g>'
 return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 100 100" preserveAspectRatio="none">{b}</svg>'
def render(s,w,h):return Image.open(io.BytesIO(cairosvg.svg2png(bytestring=s.encode(),output_width=w,output_height=h))).convert('RGBA')
def master(s,rel):
 p=V/rel;p.parent.mkdir(parents=True,exist_ok=True)
 with gzip.open(p,'wt',compresslevel=9) as f:f.write(s)
def ik(target,a,b,sign):
 x,y=target;n=math.hypot(x,y);r=max(abs(a-b)+.02,min(a+b-.02,n))
 if n<.01:x,y,n=0,r,r
 x,y=x*r/n,y*r/n
 angle=math.atan2(y,x)-math.pi/2+sign*math.acos(max(-1,min(1,(r*r+a*a-b*b)/(2*r*a))))
 k=(-math.sin(angle)*a,math.cos(angle)*a);second=math.atan2(y-k[1],x-k[0])-math.pi/2-angle
 return angle,second
def rot(v,a):return (v[0]*math.cos(a)-v[1]*math.sin(a),v[0]*math.sin(a)+v[1]*math.cos(a))
PARTS=['torso','pelvis','head']+[x+'_'+d for d in ('left','right') for x in ('upper_arm','forearm','hand','thigh','shin','foot')]
def pose(skin,frame_size,ground,back,flip,view="diagonal"):
 H={'runner':172,'devil':253,'tank':258,'swamper':206,'spitter':180,'bomber':200,'screamer':195}.get(skin,200)
 tw=round(H*(.37 if skin=='tank' else .30));th=round(H*.315);hw=round(H*.36);hh=round(H*.355)
 dims={'head':(hw,hh),'torso':(tw,th),'pelvis':(round(tw*.87),round(th*.13)),
 'upper_arm':(round(tw*(.55 if skin in ('gijoe','chief','swat') else .47)),round(th*.50)),'forearm':(round(tw*.42),round(th*.46)),'hand':(round(tw*.39),round(th*.27)),
 'thigh':(round(tw*.49),round(H*.17)),'shin':(round(tw*.47),round(H*.145)),'foot':(round(tw*.53),round(H*.105))}
 if skin=='boykisser':dims['head']=(round(H*.37),hh)
 if skin=='runner':
  for k in ('upper_arm','forearm','hand'):dims[k]=(round(dims[k][0]*1.05),round(dims[k][1]*1.15))
 l1=dims['thigh'][1]*.87;l2=dims['shin'][1]*.88;boot=dims['foot'][1]
 torso_y=ground[1]-(th*.81+(l1+l2)*.996+boot*.80)
 img={};bones={}
 for p in PARTS:
  k=p.rsplit('_',1)[0] if p.endswith(('_left','_right')) else p;w,h=dims[k]
  m=flip if k in ('torso','head','pelvis','foot') else (p.endswith('_left')^flip^back)
  vec=svg(skin,k,w,h,back,m,view,p.rsplit('_',1)[-1]);img[p]=render(vec,w*2,h*2)
  master(vec,Path(skin)/f'{view}_{("back" if back else "front")}_{("mirror" if flip else "normal")}_{p}.svgz')
  sign=-1 if p.endswith('_left') else 1;side=p.rsplit('_',1)[-1];zoff=th*.085 if (side=='right')!=flip else 0
  if k=='torso':bones[p]=('root',(ground[0],torso_y),(w*.50,h*.06))
  elif k=='head':bones[p]=('torso',(0,-2),(w*.48,h*.91))
  elif k=='pelvis':bones[p]=('torso',(0,th*.78),(w*.5,h*.15))
  elif k=='upper_arm':bones[p]=('torso',(sign*tw*.45,th*.11-zoff),(w*.5,h*.11))
  elif k=='forearm':bones[p]=('upper_arm_'+side,(0,dims['upper_arm'][1]*.79),(w*.5,h*.12))
  elif k=='hand':bones[p]=('forearm_'+side,(0,dims['forearm'][1]*.79),(w*.5,h*.13))
  elif k=='thigh':bones[p]=('torso',(sign*tw*.225,th*.81-zoff),(w*.5,h*.09))
  elif k=='shin':bones[p]=('thigh_'+side,(0,l1),(w*.5,h*.08))
  elif k=='foot':bones[p]=('shin_'+side,(0,l2),(w*.5,h*.20))
 return img,bones,tw
def fallback(parts,atlas,size,state,di,phase):
 forward=(math.cos(di*math.pi/4),math.sin(di*math.pi/4));near='left' if forward[0]>=-.01 else 'right';far='right' if near=='left' else 'left'
 angles={};shift={};strength=1 if state=='walk' else 0;beat=math.sin(phase*math.tau)
 angles['torso']=beat*.023*strength;angles['head']=-beat*.026*strength
 shift['torso']=(0,-beat*beat*2*strength)
 for limb in ('left','right'):
  p=(phase+(.5 if limb=='right' else 0))%1;a=parts['shin_'+limb]['joint'][1];b=parts['foot_'+limb]['joint'][1];amp=(a+b)*.23*strength
  if p<.6:step=amp*(1-2*p/.6);lift=0
  else:u=(p-.6)/.4;step=amp*(-1+2*u*u*(3-2*u));lift=math.sin(math.pi*u)*(a+b)*.095*strength
  bend=-1 if forward[0]>=-.01 else 1
  t1,t2=ik((forward[0]*step,(a+b)*.996+forward[1]*step*.34-lift),a,b,bend)
  angles['thigh_'+limb]=t1;angles['shin_'+limb]=t2;angles['foot_'+limb]=-t1-t2-angles['torso']
  aa=parts['forearm_'+limb]['joint'][1];bb=parts['hand_'+limb]['joint'][1]
  x=-forward[0]*step*.63 if strength else 0
  q1,q2=ik((x,(aa+bb)*(.995 if state!='attack' else .67)),aa,bb,-bend)
  angles['upper_arm_'+limb]=q1;angles['forearm_'+limb]=q2;angles['hand_'+limb]=-q1-q2
 if state=='stand':angles={};shift={}
 pos={}
 def bone(name):
  if name=='root':return (0,0,0)
  if name not in pos:
   info=parts[name];x,y,ang=bone(info['parent']);v=info['joint'];offset=shift.get(name,(0,0));dx,dy=rot((v[0]+offset[0],v[1]+offset[1]),ang);pos[name]=(x+dx,y+dy,ang+angles.get(name,0))
  return pos[name]
 order=[f'{p}_{far}' for p in ('upper_arm','forearm','hand','thigh','shin','foot')]+[f'{p}_{near}' for p in ('thigh','shin','foot')]+['pelvis','torso','head']+[f'{p}_{near}' for p in ('upper_arm','forearm','hand')]
 im=Image.new('RGBA',size)
 for p in order:
  f=parts[p];x,y,w,h=f['rect'];art=atlas.crop((x,y,x+w,y+h)).resize((w//2,h//2),Image.Resampling.LANCZOS);w,h=art.size;bx,by,ang=bone(p);px,py=f['pivot'];pad=max(w,h)
  canv=Image.new('RGBA',(w+2*pad,h+2*pad));canv.alpha_composite(art,(pad,pad))
  if abs(ang)>1e-5:canv=canv.rotate(-math.degrees(ang),Image.Resampling.BICUBIC,center=(pad+px,pad+py))
  im.alpha_composite(canv,(round(bx-px-pad),round(by-py-pad)))
 return im
def main():
 metadata={'version':4,'skins':{}}
 old_metadata=json.loads((O/'index.json').read_text()).get('skins',{}) if (O/'index.json').exists() else {}
 rig_only='--rig-only' in sys.argv
 selected={a for a in sys.argv[1:] if not a.startswith('--')}
 for skin in P:
  if selected and skin not in selected:
   if skin in old_metadata:metadata['skins'][skin]=old_metadata[skin]
   continue
  folder='enemies' if skin in ENEMY and skin not in ('zombie','devil') else 'characters'
  png=A/folder/f'{skin}_sheet.png';tres=A/folder/f'{skin}_frames.tres'
  old=Image.open(png).convert('RGBA');cells=_parse_tres_cells(tres);fw,fh=cells[0][0][2:]
  hd=2 if fw<256 else 1
  ground=(fw*hd*.55,fh*hd*.81)
  if skin in old_metadata:ground=tuple(old_metadata[skin]['ground'])
  for reg,anim,j,n in cells:
   if skin not in old_metadata and (anim=='stand_2' or anim=='handgun_stand_2'):
    x,y,w,h=reg;bb=old.crop((x,y,x+w,y+h)).getchannel('A').getbbox()
    if bb:ground=((bb[0]+bb[2])*.5*hd,bb[3]*hd)
    break
  atl=Image.new('RGBA',(2048,4096));cx=cy=4;row=0;views={}
  for back,flip,view in [(False,False,'side'),(False,False,'diagonal'),(False,False,'front'),(False,True,'diagonal'),(False,True,'side'),(True,True,'rear'),(True,False,'front'),(True,False,'rear')]:
   images,bones,tw=pose(skin,(fw*hd,fh*hd),ground,back,flip,view);parts={}
   for part,im in images.items():
    if cx+im.width+4>atl.width:cx=4;cy+=row+8;row=0
    atl.alpha_composite(im,(cx,cy));parent,point,pivot=bones[part]
    parts[part]={'rect':[cx,cy,im.width,im.height],'parent':parent,'joint':list(point),'pivot':list(pivot),'hand':[im.width*.26-pivot[0],im.height*.31-pivot[1]]}
    row=max(row,im.height);cx+=im.width+8
   views[(back,flip,view)]=parts
  atl=atl.crop((0,0,2048,cy+row+4))
  atl.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(O/f'{skin}.png',optimize=True)
  dirs={str(i):parts for i,parts in enumerate(views.values())}
  metadata['skins'][skin]={'atlas':f'res://assets/characters/skeletons/{skin}.png','directions':dirs,'ground':list(ground),'body_width':tw,'pixel_scale':2}
  if rig_only:
   print(skin,atl.size,flush=True)
   continue
  sheet=Image.new('RGBA',(old.width*hd,old.height*hd))
  for reg,anim,j,n in cells:
   x,y,w,h=(v*hd for v in reg);state=anim.rsplit('_',2)[-2];di=int(anim.rsplit('_',1)[-1]);dead=state in ('dead','dying');di=di*2 if dead else di
   im=fallback(dirs[str(di)],atl,(w,h),'stand' if dead else state,di,j/max(n,1))
   if dead:
    bb=im.getchannel('A').getbbox()
    if bb:
     cut=im.crop(bb);ang=90 if state=='dead' else 90*j/max(1,n-1);cut=cut.rotate(ang,Image.Resampling.BICUBIC,expand=True);cut.thumbnail((w-4,h-4));im=Image.new('RGBA',(w,h));im.alpha_composite(cut,((w-cut.width)//2,max(0,int(ground[1])-cut.height)))
   sheet.alpha_composite(im,(x,y))
  sheet.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(png,optimize=True)
  if hd!=1:
   text=tres.read_text();text=re.sub(r'region = Rect2\((\d+),\s*(\d+),\s*(\d+),\s*(\d+)\)',lambda m:'region = Rect2('+', '.join(str(int(v)*hd) for v in m.groups())+')',text);tres.write_text(text)
  print(skin,atl.size,flush=True)
 (O/'index.json').write_text(json.dumps(metadata,separators=(',',':')))
if __name__=='__main__':main()
