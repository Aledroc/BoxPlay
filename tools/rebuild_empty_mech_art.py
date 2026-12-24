"""Vectorize the accepted mech with the cockpit empty. Separately preserve
the foreground console/glass so the actual selected pilot skin can sit behind it."""
from pathlib import Path
import io,gzip
from PIL import Image,ImageDraw
import numpy as np,vtracer,cairosvg
R=Path(__file__).resolve().parents[1];A=R/'assets/vehicles';V=R/'art_source/vector/vehicles';V.mkdir(parents=True,exist_ok=True)
src=Image.open(R.parent/'BoxPlay-mech-empty-cockpit.png').convert('RGBA');bbox=src.getchannel('A').point(lambda k:255 if k>90 else 0).getbbox();cut=src.crop(bbox);w,h=cut.size

def trace(im):
 arr=np.array(im);arr[arr[:,:,3]<90]=0;arr[:,:,3]=np.where(arr[:,:,3]>90,255,0)
 conf=vtracer.Config(filter_speckle=4,color_precision=6,layer_difference=12,corner_threshold=54,length_threshold=2.8,path_precision=3)
 return vtracer.convert_pixels(arr.tobytes(),im.width,im.height,conf)
# Preserve full detailed exterior. Original shape and actual empty chair are
# untouched, rather than a generic vector placeholder or baked pilot face.
full=cut.copy();full.thumbnail((760,880),Image.Resampling.LANCZOS);hull=trace(full);(A/'mech_hull.svg').write_text(hull)
with gzip.open(V/'mech_hull.svgz','wt') as f:f.write(hull)
# Select only the actual foreground pilot console & control sticks. Its
# native vector alpha overlays the pilot body, making a seated character.
mask=Image.new('L',src.size);d=ImageDraw.Draw(mask)
for poly in [ [(793,355),(830,359),(848,383),(884,370),(903,349),(955,347),(990,354),(1018,378),(1045,347),(1088,346),(1115,388),(1106,400),(849,419),(795,393)], [(838,315),(874,313),(874,373),(838,381)],[(955,301),(992,301),(992,365),(955,374)] ]:d.polygon(poly,fill=255)
a=np.array(src);a[:,:,3]=np.minimum(a[:,:,3],np.array(mask));fg=Image.fromarray(a,'RGBA').crop(bbox).resize(full.size,Image.Resampling.LANCZOS);front=trace(fg)
(A/'mech_glass.svg').write_text(front)
with gzip.open(V/'mech_glass.svgz','wt') as f:f.write(front)
# The legacy preview resource keeps the existing required 360×224 size,
# preserving the hull's aspect ratio rather than flattening the mech.
im=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=hull.encode()))).convert('RGBA');im.thumbnail((352,216),Image.Resampling.LANCZOS);out=Image.new('RGBA',(360,224));out.alpha_composite(im,((360-im.width)//2,(224-im.height)//2));out.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(A/'boykisser_mech.png',optimize=True)
print('Mech hull',bbox,full.size,'empty cockpit + separate vector foreground panel')
