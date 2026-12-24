from pathlib import Path
import math,re,io,gzip
from PIL import Image,ImageOps
import vtracer,cairosvg,numpy as np
from render_hd_boxhead_sheets import _parse_tres_cells
R=Path(__file__).resolve().parents[1];A=R/'assets/enemies';file=A/'queen_frames.tres';old=Image.open(A/'queen_sheet.png').convert('RGBA')
art=Image.open(R.parent/'recovered_art/faithful-queen-mutant.png').convert('RGBA')
art=art.crop(art.getchannel('A').getbbox());art.thumbnail((750,750),Image.Resampling.LANCZOS)
a=np.array(art);a[a[:,:,3]<100]=0;a[:,:,3]=np.where(a[:,:,3]>100,255,0)
svg=vtracer.convert_pixels(a.tobytes(),art.width,art.height,vtracer.Config(filter_speckle=5,color_precision=6,layer_difference=19,corner_threshold=55,length_threshold=3.0,path_precision=3))
p=R/'art_source/skeletal/queen/queen_mutant.svgz';p.parent.mkdir(parents=True,exist_ok=True)
with gzip.open(p,'wt',compresslevel=9) as f:f.write(svg)
art=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode(),output_width=540,output_height=round(540*art.height/art.width)))).convert('RGBA')
cells=_parse_tres_cells(file);fw=cells[0][0][2];hd=2 if fw<256 else 1
sheet=Image.new('RGBA',(old.width*hd,old.height*hd))
for reg,name,j,n in cells:
 x,y,w,h=reg;state=name.rsplit('_',2)[-2];di=int(name.rsplit('_',1)[-1]);frame=old.crop((x,y,x+w,y+h));bb=frame.getchannel('A').getbbox() or (0,0,w,h)
 cw,ch=w*hd,h*hd;img=ImageOps.mirror(art) if di in (3,4,5,6) else art.copy()
 if state in ('dead','dying'):
  ang=68 if state=='dead' else 68*j/max(1,n-1);img=img.rotate(ang,Image.Resampling.BICUBIC,expand=True)
 bob=round(math.sin(j*math.tau/max(n,1))*2) if state=='walk' else 0
 img.thumbnail((max(10,int((bb[2]-bb[0])*hd*1.1)),max(10,int((bb[3]-bb[1])*hd*1.12))),Image.Resampling.LANCZOS)
 out=Image.new('RGBA',(cw,ch));center=(bb[0]+bb[2])*hd/2;floor=bb[3]*hd;out.alpha_composite(img,(max(0,min(cw-img.width,round(center-img.width/2))),max(0,min(ch-img.height,floor-img.height+bob))))
 sheet.alpha_composite(out,(x*hd,y*hd))
sheet.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(A/'queen_sheet.png',optimize=True)
if hd==2:
 file.write_text(re.sub(r'region = Rect2\((\d+),\s*(\d+),\s*(\d+),\s*(\d+)\)',lambda m:'region = Rect2('+', '.join(str(int(v)*2) for v in m.groups())+')',file.read_text()))
