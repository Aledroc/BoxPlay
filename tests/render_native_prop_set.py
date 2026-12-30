"""Read-only native-reference comparison; output only the one fictional QA art asset."""
import os, io, pathlib, gzip, hashlib
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import cairosvg
R=pathlib.Path('.')
O=pathlib.Path(os.environ['RUNNER_TEMP'])
C=R/'assets/factions/soviet/prop_candidates/native_pipeline'
REF=R/'assets/weapons/held_hd/m14.png'
MASTER=R/'art_source/vector/weapons/held_hd/m14.png.svgz'
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
original_hashes=[digest(REF),digest(MASTER)]
def raw_render(svg,sz=(220,100)):
 im=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode()))).convert('RGBA')
 im=im.crop(im.getchannel('A').getbbox())
 sc=min(sz[0]*.94/im.width,sz[1]*.90/im.height)
 im=im.resize((max(1,round(im.width*sc)),max(1,round(im.height*sc))),Image.Resampling.LANCZOS)
 out=Image.new('RGBA',sz);out.alpha_composite(im,((sz[0]-im.width)//2,(sz[1]-im.height)//2))
 return out
def paint(im):
 # Preserve line ink, alpha and geometry. Apply subtle hand-painted color
 # gradients separately to connected near-flat material areas, not the silhouette.
 src=np.array(im,dtype=np.float32);rgb=src[:,:,:3];alpha=src[:,:,3]
 h,w=alpha.shape;yy,xx=np.mgrid[:h,:w];rng=np.random.default_rng(20261230)
 lum=.25*rgb[:,:,0]+.55*rgb[:,:,1]+.20*rgb[:,:,2]
 palette=np.array([(int(c[1:3],16),int(c[3:5],16),int(c[5:7],16)) for c in [
 '#514a3b','#827960','#998f6a','#35332c','#62613f','#5e5645','#6a614b','#403d30',
 '#815038','#b17b4e','#b27a4d','#98603d','#5e3827','#ac754a','#73432e','#57513d',
 '#746b4c','#37372c','#706348','#7b7352','#7a7251','#817958','#a49b73',
 '#dfcfab','#d6ae7d','#d9a971','#cbb98c','#cab88b','#c4b38a','#484931','#444436','#938767','#62613f','#5b593e','#746b4c','#37372c']],dtype=np.float32)
 dist=((rgb[:,:,None,:]-palette[None,None,:,:])**2).sum(axis=3)
 ids=dist.argmin(axis=2);near=dist.min(axis=2)<19**2
 mask=(alpha>180)&(lum>47)&near
 drift=np.zeros((h,w),np.float32)
 # Connected-region shading. Each painted plane gets its own broad light falloff.
 visited=np.zeros((h,w),bool)
 for sy,sx in zip(*np.where(mask)):
  if visited[sy,sx]:continue
  mat=ids[sy,sx];stack=[(sy,sx)];visited[sy,sx]=True;pts=[]
  while stack:
   y,x=stack.pop();pts.append((y,x))
   for dy,dx in ((1,0),(-1,0),(0,1),(0,-1)):
    ny,nx=y+dy,x+dx
    if 0<=ny<h and 0<=nx<w and mask[ny,nx] and not visited[ny,nx] and ids[ny,nx]==mat:
     visited[ny,nx]=True;stack.append((ny,nx))
  if len(pts)<8:continue
  ys=np.array([p[0] for p in pts]);xs=np.array([p[1] for p in pts])
  u=(xs-xs.min())/max(1,xs.max()-xs.min())
  v=(ys-ys.min())/max(1,ys.max()-ys.min())
  shade=7.5*(.56-v)+3.6*(.45-u)+1.2*np.sin(u*3.1)
  drift[ys,xs]=shade
 # Smooth directional pigment grain, finer micro-wear, and modest warm reflection.
 broad=1.8*np.sin(xx*.13+yy*.075)+1.15*np.sin(xx*.36-yy*.21)+.75*np.cos(yy*.63)
 grain=rng.normal(0,.8,(h,w)).astype(np.float32)
 wood=(rgb[:,:,0]-rgb[:,:,2]>37)&(rgb[:,:,0]-rgb[:,:,1]>21)&mask
 drift+=np.where(mask,broad+grain,0)
 drift+=np.where(wood,1.9*np.sin((yy+xx*.11)*1.6)+.8*np.cos((yy+xx*.07)*3.2),0)
 # Dark ink stays solid, cream edge glints get only small natural variation.
 weight=np.clip((lum-42)/35,0,1)*np.clip((alpha-120)/110,0,1)
 weight*=np.where(lum>170,.42,1.)
 src[:,:,:3]=np.clip(rgb+drift[:,:,None]*weight[:,:,None]*np.array([1.13,1.0,.83]),0,255)
 return Image.fromarray(np.uint8(np.round(src)),'RGBA')

roles=[('КЕДР','kedr','m14',42),('ВИХРЬ','vihr','m3_grease_gun',34),('РЯБЬ','ryab','m1911',24),('БАСТИОН','bastion','m60',46),('ВЫМПЕЛ','vympel','sw_model_10',24)]
paths=[]
for _,name,ref,_ in roles:
 paths.extend([R/'assets/weapons/held_hd'/f'{ref}.png',R/'art_source/vector/weapons/held_hd'/f'{ref}.png.svgz'])
hashes={p:digest(p) for p in paths}
out={}
shape_hashes=set()
for _,name,ref,_ in roles:
 if name=='kedr':
  im=Image.open(C/'kedr_held_hd.png').convert('RGBA')
 else:
  flat=raw_render((C/f'{name}_master.svg').read_text())
  im=paint(flat)
 im.save(O/f'{name}_held_hd.png',optimize=True)
 assert im.size==(220,100)
 alpha=im.getchannel('A')
 shape_hashes.add(hashlib.sha256(alpha.tobytes()).hexdigest())
 print('PROP_SET_ITEM',name,'canvas=',im.size,'bounds=',alpha.getbbox(),'alpha_sha256=',hashlib.sha256(alpha.tobytes()).hexdigest())
 out[name]=im
assert len(shape_hashes)==5
assert all(digest(p)==h for p,h in hashes.items())
def crop(im):return im.crop(im.getchannel('A').getbbox())
def place(board,im,x,y,w,maxh):
 im=crop(im);h=max(1,round(im.height*w/im.width));ww=w
 if h>maxh:ww=round(w*maxh/h);h=maxh
 im=im.resize((ww,h),Image.Resampling.LANCZOS)
 board.alpha_composite(im,(x+(w-ww)//2,y+(maxh-h)//2))
def text(d,xy,s,size=21):
 d.text(xy,s,font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',size),fill='#e8d1a0')
board=Image.new('RGBA',(1540,1280),'#1c251a');d=ImageDraw.Draw(board)
text(d,(25,18),'BLACK LOTUS / ПЯТЬ ОРИГИНАЛЬНЫХ ИЛЛЮСТРАЦИЙ',29)
text(d,(25,60),'Слева — родные текущие held_hd, справа — новые кандидаты. Игровые оригиналы не изменены.',20)
text(d,(160,98),'ОРИГИНАЛЫ',22);text(d,(665,98),'НОВЫЕ СПРАЙТЫ',22);text(d,(1195,98),'РАВНЫЙ РАЗМЕР 1:1',19)
for i,(label,name,ref,sz) in enumerate(roles):
 y=132+i*219
 d.rectangle((15,y,1525,y+206),fill='#817555',outline='#c0b087',width=2)
 d.rectangle((130,y+9,640,y+197),fill='#8b7b55',outline='#665b3c',width=1)
 d.rectangle((650,y+9,1165,y+197),fill='#8b7b55',outline='#665b3c',width=1)
 text(d,(24,y+80),label,20)
 native=Image.open(R/'assets/weapons/held_hd'/f'{ref}.png').convert('RGBA')
 place(board,native,158,y+14,455,180)
 place(board,out[name],678,y+14,455,180)
 text(d,(1180,y+18),f'{sz} px visible width',15)
 place(board,native,1190,y+43,sz,60);place(board,out[name],1360,y+43,sz,60)
 text(d,(1182,y+133),'ОРИГ.',14);text(d,(1352,y+133),'НОВЫЙ',14)
board.convert('RGB').save(O/'native_prop_set.jpg',quality=95)
print('PROP_SET_RESULT distinct_alpha=5 original_hashes_unchanged=10')
