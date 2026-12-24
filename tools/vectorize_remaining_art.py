"""Vectorise remaining static visible project resource art, preserving file
locations, dimensions and invisible masks. Semantic terrain uses a separately
captured original grid; decorative legacy tiles can be reduced."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageEnhance
import gzip,io
import vtracer,cairosvg
R=Path(__file__).resolve().parents[1];A=R/'assets';V=R/'art_source/vector';V.mkdir(parents=True,exist_ok=True)
def write(path,im,outsize,maxtrace=600,palette=False):
 rel=path.relative_to(A);im=im.convert('RGBA')
 if palette:
  a=np.array(im,dtype=np.float32);rgb=a[:,:,:3];l=.23*rgb[:,:,0]+.65*rgb[:,:,1]+.12*rgb[:,:,2]
  spread=np.max(rgb,axis=2)-np.min(rgb,axis=2)
  mask=(spread<65)&(l>18)
  target=np.stack((l*1.04,l*1.05,l*.85),axis=2)
  rgb[mask]=rgb[mask]*.45+target[mask]*.55;a[:,:,:3]=rgb
  im=Image.fromarray(np.uint8(np.clip(a,0,255)),'RGBA')
 im.thumbnail((maxtrace,maxtrace),Image.Resampling.LANCZOS)
 ar=np.array(im);ar[ar[:,:,3]<100]=0;ar[:,:,3]=np.where(ar[:,:,3]>100,255,0)
 cfg=vtracer.Config(filter_speckle=3,color_precision=5,layer_difference=15,corner_threshold=58,length_threshold=2.8,path_precision=3)
 if im.width<3 or im.height<3 or not ar[:,:,3].any():
  svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="{im.width}" height="{im.height}"></svg>'
  if ar[:,:,3].any():
   c=ar[im.height//2,im.width//2]
   svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="{im.width}" height="{im.height}"><rect width="{im.width}" height="{im.height}" fill="#{int(c[0]):02x}{int(c[1]):02x}{int(c[2]):02x}" opacity="{float(c[3])/255}"/></svg>'
 else:
  svg=vtracer.convert_pixels(ar.tobytes(),im.width,im.height,cfg)
 master=V/(rel.as_posix()+'.svgz');master.parent.mkdir(parents=True,exist_ok=True)
 with gzip.open(master,'wt',compresslevel=9) as f:f.write(svg)
 image=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode(),output_width=outsize[0],output_height=outsize[1]))).convert('RGBA')
 if path.suffix.lower() in ('.jpg','.jpeg'):image.convert('RGB').save(path,quality=85,optimize=True)
 else:image.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(path,optimize=True)
def main():
 menu=A/'ui/vietnam/vn_bg_menu.jpg'
 write(menu,Image.open(R.parent/'recovered_art/vietnam-menu-approved.png'),Image.open(menu).size,1100)
 total=0;skips=0
 for p in sorted(A.rglob('*')):
  if p.suffix.lower() not in ('.png','.jpg','.jpeg'):continue
  rel=p.relative_to(A).as_posix()
  if (V/(rel+'.svgz')).exists() or rel.startswith(('characters/','enemies/','weapons/','stratagems/','sounds/','missions/terrain/src_','rooms/','sprites/buttons/','screens/thumbs/')) or 'hittest' in rel:
   continue
  try:
   im=Image.open(p);size=im.size
   if rel.startswith(('missions/sectors/','missions/tiles/')) or rel=='missions/op_trail_strip.jpg':
    # Not used by current procedural map renderer; original class grid
    # stored exactly in JSON. Legacy illustrations remain vectorized.
    sc=min(1.,1024/max(size));size=(round(size[0]*sc),round(size[1]*sc))
   trace=750 if rel.startswith(('missions/','ui/vietnam/')) else 480
   write(p,im,size,trace,rel.startswith(('ui/','screens/','lobby/')))
   total+=1
   if total%40==0:print(total,rel,flush=True)
  except BaseException as e:skips+=1;print("SKIP",rel,str(e)[:100],flush=True)
 print("Static art restored",total,"skipped",skips,flush=True)
if __name__=='__main__':main()
