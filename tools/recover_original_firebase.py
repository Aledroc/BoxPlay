"""Preserve the author's exact original firebase layout and prop silhouettes.
Recolor into muted reference palette and render independent native vector
masters, never replacing the camp plan with a new grid or unrelated scene.
"""
from pathlib import Path
import gzip,io
from PIL import Image
import numpy as np,vtracer,cairosvg
R=Path(__file__).resolve().parents[1];A=R/'assets/lobby';V=R/'art_source/vector/lobby';V.mkdir(parents=True,exist_ok=True)
def trace(im,rel,sz,maxtrace,precision,layer):
 im=im.convert('RGBA');im.thumbnail((maxtrace,maxtrace),Image.Resampling.LANCZOS);a=np.array(im);a[a[:,:,3]<100]=0;a[:,:,3]=np.where(a[:,:,3]>100,255,0)
 cfg=vtracer.Config(filter_speckle=5,color_precision=precision,layer_difference=layer,corner_threshold=55,length_threshold=2.8,path_precision=3)
 svg=vtracer.convert_pixels(a.tobytes(),im.width,im.height,cfg);p=V/(rel+'.svgz')
 with gzip.open(p,'wt',compresslevel=9) as f:f.write(svg)
 out=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode(),output_width=sz[0],output_height=sz[1]))).convert('RGBA')
 if rel.endswith('.jpg'):out.convert('RGB').save(A/rel,quality=90,optimize=True)
 else:out.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(A/rel,optimize=True)
# Preserve original road junctions, all paths, H, and original exact
# placement of jungle. Only suppress glare/noisy repeated microtexture.
im=Image.open(R.parent/'original-vietnam-ground.jpg').convert('RGB');arr=np.array(im,dtype=np.float32);r,g,b=[arr[:,:,i] for i in range(3)]
mask=(g>r+6)&(g>b+6);lum=.23*r+.65*g+.12*b
# Original grass was highly luminous yellow green, now matte military olive.
target=np.stack((lum*.83,lum*.95,lum*.51),2)
arr[mask]=arr[mask]*.25+target[mask]*.75
arr=np.clip(arr,0,255).astype('uint8');trace(Image.fromarray(arr,'RGB'),'vn13_ground.jpg',im.size,1450,5,16)
# Retain the author's detailed tent canvas, crate planks, radio, map table,
# actual atlas positions. Original transparent exterior is preserved.
props=Image.open(R.parent/'original-vietnam-props.png').convert('RGBA');a=np.array(props,dtype=np.float32);rgb=a[:,:,:3];l=.23*rgb[:,:,0]+.65*rgb[:,:,1]+.12*rgb[:,:,2];gr=(rgb[:,:,1]>rgb[:,:,0]+4)&(rgb[:,:,1]>rgb[:,:,2]+4);new=np.stack((l*.93,l*.98,l*.64),2);rgb[gr]=rgb[gr]*.45+new[gr]*.55;a[:,:,:3]=rgb
trace(Image.fromarray(np.uint8(np.clip(a,0,255)),'RGBA'),'vn12_atlas.png',props.size,1900,6,13)
print('Author original ground/props and placement preserved in muted vector palette')
