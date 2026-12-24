"""15 independently drawn vector components, reference-based block anatomy.
Each is a genuine SVG path design; no cutout of a whole character."""
from pathlib import Path
import math,io,json,gzip,re
from PIL import Image,ImageDraw
import cairosvg,vtracer,numpy as np
from render_hd_boxhead_sheets import _parse_tres_cells
ROOT=Path(__file__).resolve().parents[1]; A=ROOT/'assets'; V=ROOT/'art_source/skeletal'; O=A/'characters/skeletons';O.mkdir(parents=True,exist_ok=True)
V.mkdir(parents=True,exist_ok=True);(ROOT/'art_source/.gdignore').touch()
P={
'boxhead':('#59613b','#41472e','#e6b27c','plain'),'gijoe':('#252621','#171913','#edb82d','visor'),'bond':('#232421','#1b1d18','#e5b97f','suit'),'swat':('#4e5936','#373c29','#bc4b36','armor'),'bambo':('#292b25','#24241c','#b75d3e','glasses'),'chief':('#546542','#343f2b','#dfba49','armor'),'gordon':('#925733','#3b3e31','#e5a450','glasses'),'mando':('#6a6d60','#343a32','#bdbdaf','mask'),'deadpool':('#973c31','#262622','#c2b9a2','redmask'),'rambo':('#4c5937','#353d29','#bc4c38','band'),'robocop':('#93998f','#39433b','#d9d3ba','robot'),'kratos':('#756047','#4b3b2b','#bf4234','pale'),'leon':('#43534b','#293b31','#ddad67','hair'),'boykisser':('#d7d4be','#454a40','#e7a3a1','cat'),
'zombie':('#465039','#2c3525','#9a9d67','zombie'),'runner':('#5b6343','#343b2a','#9b9f70','mutant'),'devil':('#863b2e','#332823','#de8150','devil'),'screamer':('#5e5137','#372e22','#b6a36b','scream'),'spitter':('#526b3e','#30392a','#a4ac6c','mutant'),'swamper':('#3a6051','#294439','#83a58a','mutant'),'bomber':('#765537','#3b3426','#b1854e','zombie'),'tank':('#596341','#333b29','#a9a16d','armor_mutant')}
ENEMY=set(['zombie','runner','devil','screamer','spitter','swamper','bomber','tank'])
INK='#141610'; CREAM='#e2d4a9'
def rgb(c):return tuple(int(c[i:i+2],16) for i in (1,3,5))
def tone(c,k):return '#%02x%02x%02x'%tuple(max(0,min(255,round(x*k))) for x in rgb(c))
def S(d,f,stroke=INK,w=5):return f'<path d="{d}" fill="{f}" stroke="{stroke}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def L(d,c=CREAM,w=3):return S(d,'none',c,w)
def svg(skin,part,w,h,back=False,mirror=False):
 body,leg,accent,style=P[skin];enemy=skin in ENEMY
 flesh=('#a4a481' if enemy else '#e6b27c')
 if skin=='boykisser':flesh='#f4eddd'
 if skin=='devil':flesh='#9c4939'
 if skin=='kratos':flesh='#e6d9c4'
 if skin=='robocop':flesh='#a3a897'
 if skin in ('deadpool','mando'):flesh=body
 if part=='head':
  armor=style in ('visor','armor','robot','mask','redmask','armor_mutant')
  c=body if armor else flesh
  if skin=='gijoe':c='#24241f'
  p=[S('M4 20 47 3 96 24 96 80 46 97 4 77Z',c,INK,6),S('M4 20 47 3 96 24 48 43Z',tone(c,1.22),INK,6),S('M4 20 48 43 46 97 4 77Z',tone(c,.76),INK,6),S('M48 43 96 24 96 80 46 97Z',c,INK,6)]
  p += [L('M12 73 24 63 M12 66 23 56 M12 59 22 49',CREAM,2.7),L('M12 20 47 7 87 24 49 37',CREAM,3.8)]
  if back:
   if not armor and skin!='boxhead' and not enemy and skin!='boykisser':p += [S('M5 21 47 42 96 25 96 77 47 95 5 76Z','#342c24',INK,5),S('M12 17 47 5 85 23 48 37Z','#684b32',INK,2)]
   else:p += [L('M54 55 86 43 M54 66 76 58',tone(c,1.4),3.0)]
  else:
   if style in ('visor','armor','robot','mask','armor_mutant'):
    p += [S('M54 48 92 33 92 63 54 78Z',accent,INK,5)]
    if skin in ('mando','robocop'):p += [S('M72 45 83 41 83 77 72 81Z','#181c1b',INK,2)]
    if skin in ('chief','swat','gijoe'):p += [S('M28 15 46 7 75 20 53 29Z',accent,INK,2.8)]
   elif skin=='boykisser':
    p += [S('M8 22 15 1 36 15 49 16 70 3 89 13 96 24 48 43Z',flesh,INK,5),S('M15 7 29 15 16 18Z','#e7a3a1',INK,2),S('M70 10 84 15 72 21Z','#e7a3a1',INK,2),S('M58 57 64 54 64 67 58 70Z',INK,INK,1),S('M78 48 84 45 84 58 78 61Z',INK,INK,1),L('M67 71 72 72 76 67',INK,3),L('M54 77 60 74 M86 65 91 62','#e7a3a1',3)]
   else:
    if style in ('suit','glasses','hair','band','pale'):
     hair='#543625' if style in ('hair','glasses') else '#252420'
     p += [S('M4 20 47 3 96 24 96 43 48 59 48 72 31 60 31 37 4 31Z',hair,INK,4)]
     if style=='band':p += [S('M50 46 96 30 96 38 50 54Z',accent,INK,2)]
    if style=='glasses':p += [S('M50 58 69 51 69 65 50 72Z',INK,INK,2),S('M74 49 93 42 93 57 74 64Z',INK,INK,2),L('M78 58 89 47','#d15038',2.8)]
    else:p += [S('M57 60 67 56 67 68 57 72Z',INK,INK,1),S('M78 51 88 47 88 60 78 64Z',INK,INK,1)]
    if skin=='boxhead':p += [S('M30 13 53 6 76 16 52 24 52 40 42 44 42 23Z','#e9c89b','#8c633d',2.4)]
    if enemy:p += [S('M51 78 68 72 65 89 51 94Z','#6b4634',INK,2),L('M78 70 93 65',tone(flesh,.5),3.2)]
    if style=='scream':p += [S('M65 70 83 64 83 85 64 91Z','#382722',INK,3),L('M68 69 80 65','#e6e1bb',2)]
    if style=='devil':p += [S('M7 22 11 2 28 20Z','#cfa076',INK,4),S('M76 17 92 0 96 25Z','#cfa076',INK,4)]
    if style=='pale':p += [L('M74 31 76 50 69 82','#b74231',6)]
    if style=='redmask':p += [S('M50 51 70 44 70 74 50 80Z','#282522',INK,3),S('M75 41 95 34 95 63 75 69Z','#282522',INK,3),L('M56 59 66 55 M80 49 90 45','#f4e3c9',3.3)]
 elif part=='torso':
  p=[S('M9 10 34 3 87 15 95 86 67 96 8 88Z',body),S('M9 10 34 3 87 15 66 27 9 23Z',tone(body,1.38)),S('M9 23 29 33 29 90 8 88Z',tone(body,.66)),L('M12 29 21 33 20 78',CREAM,2.1)]
  if not back:
   if skin=='gijoe':p += [S('M45 29 83 20 83 31 70 35 70 91 56 94 56 39 45 43Z',accent,INK,3)]
   elif style=='suit':p += [S('M35 14 67 18 67 89 40 92Z','#d4c7a6',INK,2.8),S('M54 26 60 34 58 81 53 89 48 81 53 34Z',INK,INK,1),L('M35 17 24 31 38 47 27 58 M67 19 80 34 67 49 81 60',CREAM,2)]
   elif style in ('armor','robot','mask','armor_mutant'):p += [S('M36 28 86 21 89 57 38 64Z',tone(body,1.09),INK,3),S('M37 67 88 57 88 72 38 82Z',tone(body,.72),INK,3),S('M68 37 82 34 82 46 68 48Z',accent,INK,2)]
   elif skin=='boxhead':p += [S('M62 36 84 30 84 49 62 56Z','#ac8c55',INK,3)]
   elif skin=='boykisser':p += [S('M42 13 53 17 61 12 70 18 58 28 48 25Z','#a22e35',INK,2)]
   elif style=='glasses':p += [S('M42 17 66 21 66 89 42 92Z','#a39f8e',INK,2),L('M41 20 31 32 41 46 M66 21 77 32 66 47',CREAM,3)]
   else:p += [S('M48 37 78 33 78 55 48 61Z',tone(body,.7),INK,2)]
   if enemy:p += [S('M54 70 65 58 75 70 59 86Z','#786245',INK,3)]
  else:p += [S('M31 19 80 20 85 70 35 79Z',tone(body,.72),INK,3),L('M40 27 73 29 M42 36 71 37',CREAM,2.4)]
 elif part=='pelvis':
  p=[S('M4 9 23 3 92 10 96 30 80 92 17 94 3 68Z',leg),S('M4 9 23 3 92 10 96 30 22 33Z',tone(leg,1.25)),L('M22 36 89 33',INK,4)]
 elif part=='upper_arm':
  p=[S('M5 20 25 4 83 10 95 25 94 89 75 97 7 91Z',body),S('M5 20 25 4 83 10 95 25 76 36 5 30Z',tone(body,1.40)),S('M5 30 25 39 25 93 7 91Z',tone(body,.63))]
  if style in ('visor','armor','robot','mask','armor_mutant'):
   pad=accent if skin in ('gijoe','swat') else body
   p += [S('M4 17 24 3 85 8 96 23 94 49 74 59 5 50Z',pad),S('M4 17 24 3 85 8 96 23 74 35Z',tone(pad,1.25)),S('M74 35 96 23 94 49 74 59Z',tone(pad,.63))]
  else:p += [L('M10 55 22 47 M10 68 22 60 M10 81 22 73',CREAM,3.2)]
 elif part=='forearm':
  c=flesh if enemy and skin!='devil' else body
  p=[S('M7 10 86 5 94 20 91 85 77 96 9 94 4 78Z',c),S('M7 10 86 5 94 20 75 30 7 26Z',tone(c,1.24)),S('M7 26 27 35 25 94 9 94 4 78Z',tone(c,.65))]
  if enemy:p += [S('M49 32 63 21 74 34 63 50 49 46Z',tone(flesh,.60),INK,2.8)]
  else:p += [L('M10 44 24 36 M10 58 24 50 M10 72 24 64',CREAM,3.2)]
 elif part=='hand':
  p=[S('M7 8 80 5 94 23 95 70 77 94 34 97 7 78 4 39Z',flesh),S('M7 8 80 5 94 23 76 36 7 31Z',tone(flesh,1.08)),S('M7 31 25 40 25 89 7 78 4 39Z',tone(flesh,.72))]
 elif part in ('thigh','shin'):
  p=[S('M6 11 27 3 93 11 96 32 92 94 70 97 6 91Z',leg),S('M6 11 27 3 93 11 96 32 70 41 6 33Z',tone(leg,1.24)),S('M6 33 25 42 24 93 6 91Z',tone(leg,.62))]
  if part=='shin':p += [S('M6 71 94 69 92 94 70 97 6 91Z','#292c24',INK,3.3),L('M10 75 23 83 M10 83 23 91',CREAM,2.7)]
 elif part=='foot':
  p=[S('M5 29 24 4 63 8 77 23 95 39 96 78 76 97 5 83 3 45Z','#292b25'),S('M5 29 24 4 63 8 77 23 95 39 76 52 5 44Z','#56594c'),S('M76 52 95 39 96 78 76 97Z','#191b16'),L('M47 29 66 33 75 39',CREAM,5),L('M10 55 25 48 M10 66 25 58 M10 77 25 69',CREAM,3.4)]
 else:raise ValueError(part)
 b=''.join(p)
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
def pose(skin,frame_size,ground,back,flip):
 H={'runner':172,'devil':253,'tank':258,'swamper':206,'spitter':180,'bomber':200,'screamer':195}.get(skin,200)
 tw=round(H*(.37 if skin=='tank' else .31));th=round(H*.32);hw=round(H*.34);hh=round(H*.36)
 dims={'head':(hw,hh),'torso':(tw,th),'pelvis':(round(tw*.88),round(th*.27)),
 'upper_arm':(round(tw*.48),round(th*.51)),'forearm':(round(tw*.45),round(th*.43)),'hand':(round(tw*.40),round(th*.28)),
 'thigh':(round(tw*.46),round(H*.145)),'shin':(round(tw*.43),round(H*.125)),'foot':(round(tw*.50),round(H*.11))}
 if skin=='boykisser':dims['head']=(round(H*.37),hh)
 if skin=='runner':
  for k in ('upper_arm','forearm','hand'):dims[k]=(round(dims[k][0]*1.05),round(dims[k][1]*1.15))
 l1=dims['thigh'][1]*.83;l2=dims['shin'][1]*.84;boot=dims['foot'][1]
 torso_y=ground[1]-(th*.81+(l1+l2)*.93+boot*.80)
 img={};bones={}
 for p in PARTS:
  k=p.rsplit('_',1)[0] if p.endswith(('_left','_right')) else p;w,h=dims[k]
  m=flip if k in ('torso','head','pelvis') else (p.endswith('_left')^flip^back)
  vec=svg(skin,k,w,h,back,m);img[p]=render(vec,w,h)
  master(vec,Path(skin)/f'{("back" if back else "front")}_{("mirror" if flip else "normal")}_{p}.svgz')
  sign=-1 if p.endswith('_left') else 1;side=p.rsplit('_',1)[-1];zoff=th*.035 if (side=='right')!=flip else 0
  if k=='torso':bones[p]=('root',(ground[0],torso_y),(w*.50,h*.06))
  elif k=='head':bones[p]=('torso',(0,-2),(w*.48,h*.91))
  elif k=='pelvis':bones[p]=('torso',(0,th*.78),(w*.5,h*.15))
  elif k=='upper_arm':bones[p]=('torso',(sign*tw*.42,th*.10-zoff),(w*.5,h*.11))
  elif k=='forearm':bones[p]=('upper_arm_'+side,(0,dims['upper_arm'][1]*.79),(w*.5,h*.12))
  elif k=='hand':bones[p]=('forearm_'+side,(0,dims['forearm'][1]*.79),(w*.5,h*.13))
  elif k=='thigh':bones[p]=('torso',(sign*tw*.18,th*.81-zoff),(w*.5,h*.09))
  elif k=='shin':bones[p]=('thigh_'+side,(0,l1),(w*.5,h*.08))
  elif k=='foot':bones[p]=('shin_'+side,(0,l2),(w*.5,h*.20))
 return img,bones,tw
def fallback(parts,atlas,size,state,di,phase):
 forward=(math.cos(di*math.pi/4),math.sin(di*math.pi/4));near='right' if forward[0]>=-.01 else 'left';far='left' if near=='right' else 'right'
 angles={};shift={};strength=1 if state=='walk' else 0;beat=math.sin(phase*math.tau)
 angles['torso']=beat*.023*strength;angles['head']=-beat*.026*strength
 shift['torso']=(0,-beat*beat*2*strength)
 for limb in ('left','right'):
  p=(phase+(.5 if limb=='right' else 0))%1;a=parts['shin_'+limb]['joint'][1];b=parts['foot_'+limb]['joint'][1];amp=(a+b)*.39*strength
  if p<.6:step=amp*(1-2*p/.6);lift=0
  else:u=(p-.6)/.4;step=amp*(-1+2*u*u*(3-2*u));lift=math.sin(math.pi*u)*(a+b)*.22*strength
  bend=-1 if forward[0]>=-.01 else 1
  t1,t2=ik((forward[0]*step,(a+b)*.93+forward[1]*step*.19-lift),a,b,bend)
  angles['thigh_'+limb]=t1;angles['shin_'+limb]=t2;angles['foot_'+limb]=-t1-t2-angles['torso']
  aa=parts['forearm_'+limb]['joint'][1];bb=parts['hand_'+limb]['joint'][1]
  x=-forward[0]*step*.63 if strength else 0
  q1,q2=ik((x,(aa+bb)*(.94 if state!='attack' else .67)),aa,bb,-bend)
  angles['upper_arm_'+limb]=q1;angles['forearm_'+limb]=q2;angles['hand_'+limb]=-q1-q2
 pos={}
 def bone(name):
  if name=='root':return (0,0,0)
  if name not in pos:
   info=parts[name];x,y,ang=bone(info['parent']);v=info['joint'];offset=shift.get(name,(0,0));dx,dy=rot((v[0]+offset[0],v[1]+offset[1]),ang);pos[name]=(x+dx,y+dy,ang+angles.get(name,0))
  return pos[name]
 order=[f'{p}_{far}' for p in ('upper_arm','forearm','hand','thigh','shin','foot')]+[f'{p}_{near}' for p in ('thigh','shin','foot')]+['pelvis','torso','head']+[f'{p}_{near}' for p in ('upper_arm','forearm','hand')]
 im=Image.new('RGBA',size)
 for p in order:
  f=parts[p];x,y,w,h=f['rect'];art=atlas.crop((x,y,x+w,y+h));bx,by,ang=bone(p);px,py=f['pivot'];pad=max(w,h)
  canv=Image.new('RGBA',(w+2*pad,h+2*pad));canv.alpha_composite(art,(pad,pad))
  if abs(ang)>1e-5:canv=canv.rotate(-math.degrees(ang),Image.Resampling.BICUBIC,center=(pad+px,pad+py))
  im.alpha_composite(canv,(round(bx-px-pad),round(by-py-pad)))
 return im
def main():
 metadata={'version':3,'skins':{}}
 for skin in P:
  folder='enemies' if skin in ENEMY and skin not in ('zombie','devil') else 'characters'
  png=A/folder/f'{skin}_sheet.png';tres=A/folder/f'{skin}_frames.tres'
  old=Image.open(png).convert('RGBA');cells=_parse_tres_cells(tres);fw,fh=cells[0][0][2:]
  hd=2 if fw<256 else 1
  ground=(fw*hd*.55,fh*hd*.81)
  for reg,anim,j,n in cells:
   if anim=='stand_2' or anim=='handgun_stand_2':
    x,y,w,h=reg;bb=old.crop((x,y,x+w,y+h)).getchannel('A').getbbox()
    if bb:ground=((bb[0]+bb[2])*.5*hd,bb[3]*hd)
    break
  atl=Image.new('RGBA',(1024,2048));cx=cy=2;row=0;views={}
  for back,flip in [(False,False),(False,True),(True,False),(True,True)]:
   images,bones,tw=pose(skin,(fw*hd,fh*hd),ground,back,flip);parts={}
   for part,im in images.items():
    if cx+im.width+2>atl.width:cx=2;cy+=row+4;row=0
    atl.alpha_composite(im,(cx,cy));parent,point,pivot=bones[part]
    parts[part]={'rect':[cx,cy,im.width,im.height],'parent':parent,'joint':list(point),'pivot':list(pivot),'hand':[im.width*.52-pivot[0],im.height*.62-pivot[1]]}
    row=max(row,im.height);cx+=im.width+4
   views[(back,flip)]=parts
  atl=atl.crop((0,0,1024,cy+row+2))
  atl.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(O/f'{skin}.png',optimize=True)
  dirs={str(i):views[k] for i,k in enumerate([(False,False),(False,False),(False,False),(False,True),(False,True),(True,True),(True,False),(True,False)])}
  metadata['skins'][skin]={'atlas':f'res://assets/characters/skeletons/{skin}.png','directions':dirs,'ground':list(ground),'body_width':tw}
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
