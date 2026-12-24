"""Vectorize independently drawn reference-matched field props and
replace the exact in-game resource paths without changing gameplay size."""
from pathlib import Path
import gzip,io
import numpy as np,vtracer,cairosvg
from PIL import Image
R=Path(__file__).resolve().parents[1];A=R/'assets';V=R/'art_source/vector';src=Image.open(R.parent/'BoxPlay-new-prop-atlas.png').convert('RGBA');W,H=src.size
# The artist supplied nine isolated sprites with alpha; use actual alpha bbox.
regions=[(0,0,437,401),(437,0,875,401),(875,0,1312,401),(0,401,437,772),(437,401,875,772),(875,401,1312,772),(0,772,437,1199),(437,772,875,1199),(875,772,1312,1199)]
def trace(region):
 c=src.crop(region);c=c.crop(c.getchannel('A').point(lambda k:255 if k>90 else 0).getbbox());arr=np.array(c);arr[arr[:,:,3]<90]=0;arr[:,:,3]=np.where(arr[:,:,3]>90,255,0)
 conf=vtracer.Config(filter_speckle=3,color_precision=6,layer_difference=12,corner_threshold=52,length_threshold=2.7,path_precision=3)
 s=vtracer.convert_pixels(arr.tobytes(),c.width,c.height,conf);return s[s.index('>',s.index('<svg'))+1:s.rindex('</svg>')],c.size
arts=[trace(r) for r in regions]
def svg(i,sz=None,fill=.94):
 body,(iw,ih)=arts[i];ow,oh=sz or (iw,ih);sc=min(ow*fill/iw,oh*fill/ih);x=(ow-iw*sc)/2;y=(oh-ih*sc)/2
 return f'<svg xmlns="http://www.w3.org/2000/svg" width="{ow}" height="{oh}" viewBox="0 0 {ow} {oh}"><g transform="translate({x} {y}) scale({sc})">{body}</g></svg>'
def native(rel,i,sz=None):
 p=A/rel;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(svg(i,sz))
def png(rel,i,fill=.94):
 p=A/rel;sz=Image.open(p).size;s=svg(i,sz,fill);m=V/(rel+'.svgz');m.parent.mkdir(parents=True,exist_ok=True)
 with gzip.open(m,'wt') as f:f.write(s)
 im=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=s.encode()))).convert('RGBA');im.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(p,optimize=True)
for rel,i in [('sprites/objects/supply_pickup.png',0),('sprites/objects/fake_wall.png',1),('missions/op_samples.png',6),('missions/op_flag.png',7),('missions/props/prop_ruin_wall.png',8)]:png(rel,i)
for n,i in [('supply_crate',0),('sandbag_wall',1),('radio',2),('trophy_dogtag',3),('trophy_intel',4),('trophy_blackbox',5),('sample_case',6),('field_flag',7),('ruin_wall',8)]:native('stratagems/visuals/'+n+'.svg',i)
# The held barricade and icon are the same item as the deployable object.
for sub in ['held_hd','sprites','icons']:
 p=f'weapons/{sub}/fake_wall.png'
 if (A/p).exists():png(p,1)
print('Integrated nine isolated field props across actual game art paths')
