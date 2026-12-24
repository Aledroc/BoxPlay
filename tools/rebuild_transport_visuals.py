"""Convert the approved isolated transport and drum art into native SVGs
and compatible high-density textures on every actual gameplay resource path."""
from pathlib import Path
import io,gzip,re
import numpy as np
from PIL import Image
import vtracer,cairosvg
R=Path(__file__).resolve().parents[1];A=R/'assets';V=R/'art_source/vector';SRC=R.parent/'new-camp-equipment-approved.png'
src=Image.open(SRC).convert('RGBA');w,h=src.size

def trace(region):
    p=src.crop(region);bb=p.getchannel('A').point(lambda k:255 if k>100 else 0).getbbox();p=p.crop(bb)
    arr=np.array(p);arr[arr[:,:,3]<100]=0;arr[:,:,3]=np.where(arr[:,:,3]>100,255,0)
    cfg=vtracer.Config(filter_speckle=3,color_precision=6,layer_difference=12,corner_threshold=52,length_threshold=2.6,path_precision=3)
    s=vtracer.convert_pixels(arr.tobytes(),p.width,p.height,cfg)
    body=s[s.index('>',s.index('<svg'))+1:s.rindex('</svg>')]
    return body,p.size

def native(name,art,size=None,fill=.94):
    body,(iw,ih)=art;ow,oh=size or (iw,ih)
    sc=min(ow*fill/iw,oh*fill/ih);x=(ow-iw*sc)*.5;y=(oh-ih*sc)*.5
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{ow}" height="{oh}" viewBox="0 0 {ow} {oh}"><g transform="translate({x} {y}) scale({sc})">{body}</g></svg>'

def save_svg(rel,art,sz=None):
    svg=native(rel,art,sz);p=A/rel;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(svg);return svg

def png(rel,art,fill=.94):
    p=A/rel;sz=Image.open(p).size;svg=native(rel,art,sz,fill)
    master=V/(rel+'.svgz');master.parent.mkdir(exist_ok=True,parents=True)
    with gzip.open(master,'wt') as f:f.write(svg)
    im=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode()))).convert('RGBA');im.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(p,optimize=True)

jeep=trace((0,0,615,637));huey=trace((615,0,w,637));green=trace((0,637,656,h));red=trace((656,637,w,h))
save_svg('lobby/decor/jeep.svg',jeep);save_svg('lobby/decor/huey.svg',huey)
save_svg('lobby/decor/fuel_drum.svg',green)
save_svg('sprites/objects/barrel.svg',red,(288,368))
for rel,art in [('missions/op_jeep.png',jeep),('missions/op_helicopter.png',huey),('sprites/objects/barrel.png',red),('weapons/sprites/barrel.png',red),('weapons/icons/barrel.png',red),('weapons/held_hd/barrel.png',red),('sprites/hud/icon_barrel.png',red)]:
    if (A/rel).exists():png(rel,art)
print('Restored every current Jeep/Huey/barrel sprite path and native SVG resources')
