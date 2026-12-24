"""Rebuild recovered approved environment illustrations into actual vector
masters and the exact existing game resource sizes; no map geometry changes."""
from pathlib import Path
import io,gzip,re,json
from PIL import Image,ImageEnhance,ImageOps
import numpy as np
import vtracer,cairosvg
ROOT=Path(__file__).resolve().parents[1]
A=ROOT/'assets';SRC=ROOT.parent/'recovered_art'; V=ROOT/'art_source/vector'; V.mkdir(parents=True,exist_ok=True)
(ROOT/'art_source/.gdignore').touch()
def save_vec(im,rel,size=None,maxtrace=950):
 im=im.convert('RGBA'); original=size or im.size
 im.thumbnail((maxtrace,maxtrace),Image.Resampling.LANCZOS)
 arr=np.array(im);arr[arr[:,:,3]<100]=0;arr[:,:,3]=np.where(arr[:,:,3]>100,255,0)
 cfg=vtracer.Config(filter_speckle=6,color_precision=5,layer_difference=19,corner_threshold=58,length_threshold=3.0,path_precision=3)
 svg=vtracer.convert_pixels(arr.tobytes(),im.width,im.height,cfg)
 master=V/(str(rel)+'.svgz');master.parent.mkdir(parents=True,exist_ok=True)
 with gzip.open(master,'wt',compresslevel=9) as f:f.write(svg)
 png=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode(),output_width=original[0],output_height=original[1]))).convert('RGBA')
 p=A/rel;p.parent.mkdir(parents=True,exist_ok=True)
 if p.suffix.lower() in ('.jpg','.jpeg'):png.convert('RGB').save(p,quality=89,optimize=True)
 else:png.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(p,optimize=True)
 return png
def size(rel):return Image.open(A/rel).size
def cell(sheet,cols,rows,idx):
 im=Image.open(SRC/sheet).convert('RGBA'); x=idx%cols;y=idx//cols;w,h=im.size
 a=im.crop((round(x*w/cols),round(y*h/rows),round((x+1)*w/cols),round((y+1)*h/rows)))
 bb=a.getchannel('A').point(lambda x:255 if x>100 else 0).getbbox()
 return a.crop(bb) if bb else a
def fit(im,sz,fill=.91):
 im=im.convert('RGBA');im.thumbnail((int(sz[0]*fill),int(sz[1]*fill)),Image.Resampling.LANCZOS)
 # enlarge when the source has fewer pixels than the destination.
 if max(im.size)<max(sz)*.7:
  scale=min(sz[0]*fill/im.width,sz[1]*fill/im.height)
  im=im.resize((max(1,round(im.width*scale)),max(1,round(im.height*scale))),Image.Resampling.LANCZOS)
 dest=Image.new('RGBA',sz);dest.alpha_composite(im,((sz[0]-im.width)//2,(sz[1]-im.height)//2));return dest
def seamless(im):
 arr=np.asarray(im.convert('RGB'),dtype=np.float32);h,w,_=arr.shape
 # Crossfade only boundary pixels, preserve broad internal texture shapes.
 n=min(24,h//8,w//8)
 for k in range(n):
  t=(1-k/n)*.5
  l=arr[:,k].copy();r=arr[:,-1-k].copy()
  arr[:,k]=l*(1-t)+r*t;arr[:,-1-k]=r*(1-t)+l*t
  u=arr[k].copy();d=arr[-1-k].copy()
  arr[k]=u*(1-t)+d*t;arr[-1-k]=d*(1-t)+u*t
 return Image.fromarray(arr.astype('uint8'),'RGB')
# New single wide scene, with no mirrored strip.
save_vec(Image.open(ROOT.parent/'new-vietnam-lobby.png'),'lobby/vn13_ground.jpg',(2368,1332),1150)
# The approved artwork of the existing stations is packed into the original
# atlas regions, preserving the interaction and obstacle positions exactly.
atlas=Image.new('RGBA',size('lobby/vn12_atlas.png'))
specs=[(0,(184,79,277,566)),(1,(642,218,525,307)),(2,(1210,190,519,417)),(4,(209,730,253,321)),(5,(709,718,388,376)),(6,(1246,732,460,382)),(7,(1880,728,327,371)),(8,(129,1256,401,359)),(9,(651,1270,511,345)),(10,(1208,1402,530,92)),(11,(1838,1223,409,426))]
for idx,(x,y,w,h) in specs:
 im=fit(cell('voxel-camp-props.png',4,3,idx),(w,h),.98)
 atlas.alpha_composite(im,(x,y))
save_vec(atlas,'lobby/vn12_atlas.png',atlas.size,1700)
# Props from the approved environment sheet, including upright vegetation.
props={'vn_palm_1':0,'vn_palm_2':0,'vn_palm_3':0,'prop_palm_tree':0,'tree_large':0,'tree_small':0,'prop_jungle_bush':1,'prop_boulder':4,'prop_fallen_log':5,'prop_ruin_wall':6,'prop_crater':7,'prop_artillery':6,'bridge_rail':11,'wood_planks':11}
for nm,idx in props.items():
 rel=f'missions/props/{nm}.png'
 if not (A/rel).exists():continue
 art=cell('voxel-environment-props.png',4,4,idx)
 if nm=='vn_palm_2':art=ImageOps.mirror(art)
 if nm=='vn_palm_3':art=ImageEnhance.Brightness(art).enhance(.88)
 save_vec(fit(art,size(rel)),rel,size(rel),450)
for nm,idx in {'grass_tuft':2,'fern':2,'small_bush':1,'bamboo_clump':3}.items():
 rel=f'missions/foliage/{nm}.png';art=cell('voxel-environment-props.png',4,4,idx)
 # Original QuadMesh negative Y was paired with an upside-down texture.
 # Keep actual texture upright, and the renderer now uses positive height.
 save_vec(fit(art,size(rel)),rel,size(rel),450)
terrain=Image.open(SRC/'calm-terrain.png').convert('RGB')
for name,idx in {'grass':0,'moss':1,'mud':2,'silt':3,'dirt_road':4,'river_water':5}.items():
 im=terrain.crop(((idx%3)*512,(idx//3)*512,(idx%3+1)*512,(idx//3+1)*512))
 rel=f'missions/terrain/{name}.png'
 save_vec(seamless(im),rel,size(rel),512)
save_vec(Image.open(SRC/'vietnam-menu-approved.png'),'screens/main_bg.png',(1672,941),1150)
save_vec(Image.open(SRC/'quality-0.png'),'missions/op_island_map.jpg',size('missions/op_island_map.jpg'),1150)
print('Restored camp, environment, terrain, menu and island art')
