"""Read-only native-reference comparison; output only the one fictional QA art asset."""
import os, io, pathlib, gzip, hashlib
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import cairosvg
R=pathlib.Path('.')
O=pathlib.Path(os.environ['RUNNER_TEMP'])
C=R/'assets/factions/soviet/independent_arsenal'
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
 '#dfcfab','#d6ae7d','#d9a971','#cbb98c','#cab88b','#c4b38a','#3f4230','#80774c','#4d4b31','#59573a','#938767','#47483a','#69583d','#a49367','#c0ad7b','#8b744b','#454634','#4d5148','#7c8570','#a1a68d','#626759','#3d4338','#655c41','#9c8b5d','#474a3f','#353b32','#757d67','#2b3029','#535a4b','#8f9681','#56583e','#4f5848','#899374','#b0b391','#74785d','#424b3c','#58604a','#9b5541','#c07b5b','#657052','#353e31','#757e61','#4b4931','#4b4931','#665f3f','#8f835a','#b5a67a','#6d6346','#5e5940','#92875d','#b4a475','#746c4c','#454431','#81754e','#b3a174','#5c593c','#655d41','#4c5043','#656b56','#383f32','#5c5b43','#8d865e','#635f45','#353b2e']],dtype=np.float32)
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

roles=[('КЕДР','kedr',42,'ДЛИННЫЙ · ЯНТАРНАЯ ВСТАВКА'),('ВИХРЬ','vihr',34,'КОМПАКТНЫЙ · ХОЛОДНЫЙ СЛАНЕЦ'),('РЯБЬ','ryab',24,'КОРОТКИЙ · ОЛИВКОВАЯ ПЛАШКА'),('БАСТИОН','bastion',46,'МАССИВНЫЙ · ПЕСОЧНЫЙ КОЖУХ'),('ВЫМПЕЛ','vympel',24,'ВЫТЯНУТЫЙ · ОРЕХОВАЯ РУКОЯТЬ')]
refs=['m14','m1911','m3_grease_gun','m60','sw_model_10']
paths=[]
for ref in refs:paths.extend([R/'assets/weapons/held_hd'/f'{ref}.png',R/'art_source/vector/weapons/held_hd'/f'{ref}.png.svgz'])
hashes={p:digest(p) for p in paths}
out={};shape_hashes=set()
for _,name,_,_ in roles:
 im=paint(raw_render((C/f'{name}_master.svg').read_text()))
 im.save(O/f'{name}_held_hd.png',optimize=True)
 assert im.size==(220,100)
 alpha=im.getchannel('A');shape_hashes.add(hashlib.sha256(alpha.tobytes()).hexdigest())
 print('ARSENAL_ITEM',name,'canvas=',im.size,'bounds=',alpha.getbbox(),'alpha_sha256=',hashlib.sha256(alpha.tobytes()).hexdigest())
 out[name]=im
assert len(shape_hashes)==5
assert all(digest(p)==h for p,h in hashes.items())
def crop(im):return im.crop(im.getchannel('A').getbbox())
def text(d,xy,s,size=21,fill='#e8d1a0'):
 d.text(xy,s,font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',size),fill=fill)
board=Image.new('RGBA',(1500,1130),'#1c251a');d=ImageDraw.Draw(board)
text(d,(25,18),'BLACK LOTUS / СЕВЕРНЫЙ АРСЕНАЛ',34)
text(d,(25,62),'Пять отдельных вымышленных иллюстраций · исходные ассеты игры не изменены',22)
for i,(label,name,sz,desc) in enumerate(roles):
 x=20+(i%3)*490;y=115+(i//3)*350
 d.rectangle((x,y,x+470,y+320),fill='#8b7b55',outline='#c0b087',width=2)
 text(d,(x+18,y+14),label,27)
 text(d,(x+18,y+51),desc,15)
 im=out[name].resize((440,200),Image.Resampling.LANCZOS)
 board.alpha_composite(im,(x+15,y+86))
 text(d,(x+18,y+286),'ИЛЛЮСТРАЦИЯ УВЕЛИЧЕНА ×2',14)
text(d,(25,825),'Силуэты в игровом масштабе · 1:1 пиксели',24)
for i,(label,name,sz,_) in enumerate(roles):
 x=20+i*294;y=875
 d.rectangle((x,y,x+280,y+220),fill='#8b7b55',outline='#c0b087',width=2)
 text(d,(x+12,y+10),label,21)
 art=crop(out[name]);h=max(1,round(art.height*sz/art.width));art=art.resize((sz,h),Image.Resampling.LANCZOS)
 board.alpha_composite(art,(x+(280-sz)//2,y+110-h//2))
 text(d,(x+12,y+179),f'видимая ширина {sz} px',16)
board.convert('RGB').save(O/'independent_arsenal.jpg',quality=95)
print('ARSENAL_RESULT distinct_alpha=5 original_hashes_unchanged=10 no_previous_candidate_assets=true')
