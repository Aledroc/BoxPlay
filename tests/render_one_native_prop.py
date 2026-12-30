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
 '#dfcfab','#d6ae7d','#d9a971','#cbb98c','#cab88b','#c4b38a']],dtype=np.float32)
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
master=(C/'kedr_master.svg').read_text()
flat=raw_render(master)
candidate=paint(flat)
candidate.save(O/'kedr_held_hd.png',optimize=True)
native=Image.open(REF).convert('RGBA')
native_flat=raw_render(gzip.open(MASTER,'rt').read())
assert original_hashes==[digest(REF),digest(MASTER)]
def crop(im):return im.crop(im.getchannel('A').getbbox())
def place(board,im,x,y,w,maxh):
 im=crop(im);h=max(1,round(im.height*w/im.width));ww=w
 if h>maxh:ww=round(w*maxh/h);h=maxh
 im=im.resize((ww,h),Image.Resampling.LANCZOS)
 board.alpha_composite(im,(x+(w-ww)//2,y+(maxh-h)//2))
def text(d,xy,s,size=21):
 d.text(xy,s,font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',size),fill='#e8d1a0')
board=Image.new('RGBA',(1280,920),'#1c251a');d=ImageDraw.Draw(board)
text(d,(25,18),'BLACK LOTUS / КЕДР — ОДИН НОВЫЙ ЭСКИЗ',29)
text(d,(25,60),'Сравнение с оригиналом и его исходной векторной версией',20)
for i,(title,im) in enumerate([('ОРИГИНАЛ · текущий held_hd',native),('НОВЫЙ · окрашенный эскиз',candidate),('ОРИГИНАЛ · плоский SVG-мастер',native_flat),('НОВЫЙ · плоский SVG-мастер',flat)]):
 x=20+(i%2)*630;y=106+(i//2)*270
 d.rectangle((x,y,x+610,y+254),fill='#8b7b55',outline='#c0b087',width=2)
 text(d,(x+15,y+12),title,21)
 place(board,im,x+40,y+45,530,195)
text(d,(25,660),'Равный видимый размер · 1:1 пиксели (42 px)',20)
for i,(title,im) in enumerate([('ОРИГИНАЛ',native),('КЕДР',candidate)]):
 x=20+i*630;y=700
 d.rectangle((x,y,x+610,y+190),fill='#8b7b55',outline='#c0b087',width=2)
 text(d,(x+15,y+10),title,20)
 place(board,im,x+270,y+55,42,44)
board.convert('RGB').save(O/'native_prop_one.jpg',quality=95)
print('ONE_PROP_RESULT read_only_originals=true source_canvas=',candidate.size,'alpha_bounds=',candidate.getchannel('A').getbbox())
