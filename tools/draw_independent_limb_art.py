"""Draw independent faceted limb meshes from individual anatomical landmarks.
Each limb is a complete native vector object; nothing is cropped from another
body layer. The approved heads, costume fronts and backpacks remain untouched.
Original costume palettes are sampled only to preserve characters' identity.
After generating, run split_independent_atlases.py against the verified base.
"""
from pathlib import Path
from PIL import Image,ImageDraw
import json,math,numpy as np,gzip,hashlib
from scipy.spatial import ConvexHull
R=Path(__file__).resolve().parents[1]; O=R/'assets/characters/skeletons'; V=R/'art_source/reference_parts'
INDEX=O/'index.json'; idx=json.loads(INDEX.read_text()); children={'upper_arm':'forearm','forearm':'hand','thigh':'shin','shin':'foot'}
ARMOR={'chief','swat','mando','robocop','gordon','gijoe','devil','tank','bomber'}
ZOMBIES={'zombie','runner','devil','screamer','spitter','swamper','bomber','tank'}
def tone(c,d):return tuple(max(0,min(255,round(x*d))) for x in c)
def rgb(c):return '#%02x%02x%02x'%c
def palette(im):
 a=np.asarray(im.convert('RGBA')); px=a[(a[:,:,3]>225)&(a[:,:,:3].max(axis=2)>58)&(a[:,:,:3].max(axis=2)<246),:3]
 if len(px)<10:return (100,103,71)
 # Dominant non-outline material; do not desaturate a character's own hue.
 q=(px//16)*16+8; u,n=np.unique(q,axis=0,return_counts=True); return tuple(map(int,u[n.argmax()]))
for skin,data in idx['skins'].items():
 src=Image.open(O/f'{skin}.png').convert('RGBA'); base_h=int(data.get('independent_base_h',src.height)); data['independent_base_h']=base_h; src=src.crop((0,0,src.width,base_h)); atlas=Image.new('RGBA',(src.width,base_h+2048)); atlas.alpha_composite(src)
 x,y,row=4,base_h+4,0; saved={}; rendered=0
 for ds,pose in data['directions'].items():
  direction=int(ds)
  for name,part in pose.items():
   if name in ('head','torso','pelvis'):continue
   typ,side=name.rsplit('_',1); near=side==('right' if direction in (3,4,5) else 'left')
   old=part['rect']; im=src.crop((old[0],old[1],old[0]+old[2],old[1]+old[3])); c=palette(im)
   w=float(data['body_width']); dark=tone(c,.46); shade=tone(c,.74); light=tone(c,1.38); ink=(13,15,11)
   # The reference's strong dark shoes, broad pale fists, cream edges and
   # deliberately chunky black contour. Palette choices are costume-specific.
   pants={'boxhead':(74,77,43),'gijoe':(45,45,33),'bond':(48,47,37),'swat':(71,79,43),'bambo':(53,54,38),'chief':(65,75,47),'gordon':(152,74,27),'mando':(48,48,41),'deadpool':(136,44,35),'rambo':(65,73,43),'robocop':(131,135,132),'kratos':(103,64,46),'leon':(57,56,41),'boykisser':(77,82,47)}
   if typ in ('thigh','shin') and skin in pants:c=pants[skin] if typ=='thigh' or skin not in ('gordon','mando') else (48,48,43)
   if typ=='foot':c=(49,47,38) if skin not in ZOMBIES else (55,57,38)
   if typ=='hand' and skin not in ZOMBIES and skin not in ('robocop','deadpool','gijoe'):c=(223,177,116)
   if typ=='hand' and skin in ZOMBIES:c=(121,129,73)
   if skin=='boykisser' and typ in ('upper_arm','forearm','hand'):c=(233,220,193)
   dark=tone(c,.48);shade=tone(c,.76);light=(232,203,146) if typ=='foot' else tone(c,1.34)
   if skin=='boykisser' and typ in ('upper_arm','forearm','hand'):light=(250,241,218);shade=(189,182,161);dark=(142,135,112)

   # Joint frames use actual skeletal lengths; the outline extends through
   # each joint, not the rectangular bounds of the old occluded silhouette.
   if typ in children:
    dx,dy=pose[children[typ]+'_'+side]['joint']; length=max(8,math.hypot(dx,dy)); ux,uy=dx/length,dy/length
   else:
    ux,uy=0.,1.;length=max(9,w*(.31 if typ=='hand' else .34))
   vx,vy=uy,-ux
   width=w*({'upper_arm':.52,'forearm':.47,'hand':.47,'thigh':.54,'shin':.50,'foot':.65}[typ])*(1 if near else .92)
   if skin in ('runner','spitter','screamer'):width*=.87
   if skin in ('tank','devil'):width*=1.14
   width=max(10,width); hw=width/2
   polygons=[]
   def p(t,z):return (ux*length*t+vx*hw*z,uy*length*t+vy*hw*z)
   def poly(pts,color,outline=None,stroke=2.65):polygons.append(([p(t,z) for t,z in pts], color, outline,stroke))
   # Joint overlaps use a narrow rounded bevel, then a broad solid face.
   if typ=='foot':
    toe=1 if direction in (0,1,2,7) else -1 if direction in(3,4,5) else 0
    # Broad boot has a flat thick sole and a deliberate toe box; no dangling wedge.
    poly([(-.20,-.73),(-.20,.69),(.18,1.14*max(.83,toe)),(.78,1.19),(1.04,.83),(1.04,-.96),(.76,-1.13),(.15,-.86)],dark,ink)
    poly([(-.18,-.67),(-.18,.67),(.26,1.12),(.64,1.13),(.80,.77),(.80,-.92),(.49,-1.05),(.12,-.82)],c)
    poly([(-.17,-.67),(-.17,.65),(.08,1.02),(.29,.50),(.27,-.82)],light)
    poly([(.28,.50),(.08,1.02),(.64,1.13),(.8,.77),(.78,.32)],shade)
    poly([(.79,-.92),(.79,.77),(1.04,.83),(1.04,-.96),(.78,-1.13),(.65,-1.05)],dark,ink,1.0)
    if skin!='boykisser':poly([(.12,-.62),(.21,.62),(.33,.63),(.25,-.60)],dark,None)
    for t in (.37,.48,.59):poly([(t,-.80),(t+.075,-.48),(t+.035,-.44),(t-.045,-.77)],light)
   elif typ=='hand':
    poly([(-.27,-.55),(-.25,.62),(.05,.86),(.36,1.10),(.87,.86),(1.03,.30),(.94,-.73),(.62,-1.02),(.13,-.88)],c,ink)
    poly([(-.25,-.50),(-.23,.57),(.14,.79),(.28,.18),(.20,-.80)],light)
    poly([(.28,.18),(.14,.79),(.36,1.10),(.87,.86),(1.03,.30),(.80,.12)],shade)
    poly([(.49,-.80),(.55,-.37),(.84,-.30),(.89,-.42),(.76,-.88)],dark)
    if skin=='boykisser':poly([(.71,-.30),(.74,.27),(.93,.21),(.96,-.24)],(164,117,127))
   else:
    q=.87 if typ in ('upper_arm','thigh') else .77
    poly([(-.23,-.64),(-.23,.64),(.07,1),(.72,q),(1.20,.57),(1.20,-.57),(.74,-q),(.07,-1)],c,ink)
    poly([(-.21,-.57),(-.21,.57),(.08,.99),(.20,.39),(.19,-.83)],light)
    poly([(.20,.39),(.08,.99),(.72,q),(1.20,.57),(1.20,.06),(.56,.19)],shade)
    poly([(.84,-.72),(.91,.70),(1.20,.57),(1.20,-.57)],dark)
    if skin in ARMOR:
     poly([(.16,-.71),(.19,.58),(.62,.50),(.74,.12),(.60,-.76)],light,ink,1.25)
     poly([(.25,-.63),(.28,.46),(.57,.40),(.62,.05),(.52,-.65)],c)
     poly([(.39,-.63),(.39,-.21),(.43,-.17),(.43,-.60)],dark)
    elif skin in ZOMBIES:
     poly([(.55,-.88),(.68,-.46),(.48,-.10),(.78,.19),(.69,.60),(.86,.85),(.91,.72),(.78,.23),(.86,-.16),(.61,-.54)],dark)
     poly([(.31,-.59),(.44,-.16),(.51,-.22),(.40,-.64)],tone(c,.67))
    elif skin=='boykisser':
     poly([(.48,-.77),(.55,-.38),(.59,-.60),(.67,-.23),(.67,-.76)],shade)
    else:
     poly([(.27,-.84),(.30,-.25),(.39,-.20),(.44,-.83)],shade)
     poly([(.62,-.80),(.64,-.25),(.70,-.19),(.73,-.73)],light)
     for t in (.27,.41,.55):poly([(t,-.89),(t+.10,-.44),(t+.035,-.40),(t-.05,-.86)],tone(light,.87))
   pts=[p for pp,*_ in polygons for p in pp]; minx=math.floor(min(p[0] for p in pts)-3);miny=math.floor(min(p[1] for p in pts)-3);maxx=math.ceil(max(p[0] for p in pts)+3);maxy=math.ceil(max(p[1] for p in pts)+3)
   ww,hh=(maxx-minx)*2,(maxy-miny)*2; ss=4; canv=Image.new('RGBA',(ww*ss,hh*ss)); draw=ImageDraw.Draw(canv)
   svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="{ww}" height="{hh}" viewBox="{minx} {miny} {maxx-minx} {maxy-miny}">'
   for pp,col,outline,sw in polygons:
    xy=[((px-minx)*2*ss,(py-miny)*2*ss) for px,py in pp]
    draw.polygon(xy,fill=col+(255,))
    if outline:draw.line(xy+[xy[0]],fill=outline+(255,),width=round(sw*2*ss),joint='curve')
    svg+=f'<polygon points="'+ ' '.join(f'{px:.3f},{py:.3f}' for px,py in pp)+f'" fill="{rgb(col)}" stroke="{rgb(outline) if outline else "none"}" stroke-width="{sw}" stroke-linejoin="round"/>'
   svg+='</svg>'; (V/skin).mkdir(exist_ok=True)
   with gzip.open(V/skin/f'independent_{ds}_{name}.svgz','wt') as f:f.write(svg)
   canv=canv.resize((ww,hh),Image.Resampling.LANCZOS); hashv=hashlib.sha256(canv.tobytes()+str((ww,hh)).encode()).digest()
   if hashv not in saved:
    if x+ww+8>atlas.width:x=4;y+=row+8;row=0
    if y+hh+8>atlas.height:
     new=Image.new('RGBA',(atlas.width,atlas.height+2048));new.alpha_composite(atlas);atlas=new
    atlas.alpha_composite(canv,(x,y));saved[hashv]=[x,y,ww,hh];x+=ww+8;row=max(row,hh);rendered+=1
   part['independent_rect']=saved[hashv];part['independent_pivot']=[-minx,-miny]
   hull=np.array([[(px-minx)*2,(py-miny)*2] for px,py in polygons[0][0]]); part['independent_hit_polygon']=[[round(float(v),3) for v in hull[i]] for i in ConvexHull(hull).vertices]
   if typ=='hand':part['independent_grip']=[round(length*.53,2),round(length*.60,2)]
 atlas.crop((0,0,atlas.width,y+row+8)).save(O/f'{skin}.png',optimize=True)
 print(skin,rendered,'fully independent limb views',flush=True)
idx['independent_limb_art']=True;INDEX.write_text(json.dumps(idx,separators=(',',':')))
