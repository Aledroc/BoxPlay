"""Artwork-only mock based on existing game icons. Same alpha silhouette;
ornamental surface patterns only, no geometry or gameplay changes."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import numpy as np
R=Path(__file__).resolve().parents[1]
FONT=R/'assets/fonts/field'
F=lambda n,head=False:ImageFont.truetype(str(FONT/('Oswald-Bold.ttf' if head else 'IBMPlexSans-Bold.ttf')),n)
# Hand-authored surface masks limited to decorative panel interiors, away
# from icon silhouettes. Existing black line work remains unchanged.
PANELS={
 'ithaca_37':[(3,33,65,68),(70,35,111,58),(112,44,155,60)],
 'm16a1':[(4,33,56,70),(60,35,112,58),(117,34,175,55)],
 'm1911':[(45,30,171,58),(48,57,96,92)],
 'm3_grease_gun':[(60,22,157,49),(67,52,102,81)],
}
PALETTES={
 'a1':('#63694a','#8e986e','#c5c6a0','#3d4833'),
 'a2':('#4b593b','#758b57','#d0ca99','#c4b376'),
 'a3':('#383f29','#65734a','#e3d6a5','#96a365'),
 'b1':('#8b4937','#bb7757','#e8bf95','#582f28'),
 'b2':('#5e5440','#a99771','#e1c99b','#2d2b24'),
 'b3':('#37302a','#876346','#dfbe79','#8b4937'),
 'c1':('#49565a','#78878a','#d2d0b6','#343c42'),
 'c2':('#5d5a48','#a49168','#cfca9e','#546a69'),
 'c3':('#303b41','#6c8085','#e7d5a6','#9b6b3f')}
def rgba(c):return tuple(bytes.fromhex(c[1:]))
def variant(key,style):
 im=Image.open(R/'assets/weapons/held_hd'/f'{key}.png').convert('RGBA')
 if style=='base':return im
 a=np.array(im);x=a[:,:,:3].astype(float);lum=.299*x[:,:,0]+.587*x[:,:,1]+.114*x[:,:,2]
 c0,c1,c2,c3=map(rgba,PALETTES[style]);out=a.copy()
 # Keep original silhouette and black contours, remap only the visible painted surface.
 for j,(x0,y0,x1,y1) in enumerate(PANELS[key]):
  yy,xx=np.mgrid[y0:y1,x0:x1];sub=lum[y0:y1,x0:x1];alpha=a[y0:y1,x0:x1,3]
  # preserve ink, highlights and faceted shading with a fixed normalized palette.
  blend=np.clip((sub-35.)/150.,0,1)
  paint=np.array(c0)[None,None,:]*(1-blend[:,:,None])+np.array(c1)[None,None,:]*blend[:,:,None]
  hi=np.clip((sub-155)/80.,0,1)
  paint=paint*(1-hi[:,:,None])+np.array(c2)[None,None,:]*hi[:,:,None]
  mask=(alpha>180)&(sub>45)
  out[y0:y1,x0:x1,:3]=np.where(mask[:,:,None],np.clip(paint,0,255),out[y0:y1,x0:x1,:3]).astype('uint8')
 # Actual original-style decorative motifs. Overlay only on opaque pixels and
 # never exceed original shape: no movement or gameplay metadata is changed.
 layer=Image.new('RGBA',im.size);d=ImageDraw.Draw(layer)
 for j,(x0,y0,x1,y1) in enumerate(PANELS[key][:2]):
  w=x1-x0;h=y1-y0
  if style=='a1':
   for i in range(-1,4):
    x=x0+i*max(9,w//4)
    d.line([(x,y0+3),(x+9,y1-4)],fill=c3+(255,),width=3)
    d.line([(x+3,y0+3),(x+12,y1-4)],fill=c2+(190,),width=1)
  elif style=='a2':
   # broad angular leaves with large elements (visible on small UI thumbnails).
   d.polygon([(x0+2,y0+8),(x0+w*.40,y0+3),(x0+w*.31,y0+h*.55),(x0+w*.58,y1-2),(x0+w*.2,y1-4)],fill=c3+(225,))
   d.polygon([(x0+w*.65,y0+2),(x1-3,y0+h*.35),(x0+w*.84,y1-3),(x0+w*.52,y0+h*.62)],fill=c1+(255,))
   d.line([(x0+w*.21,y0+h*.3),(x0+w*.38,y0+h*.65)],fill=c2+(230,),width=2)
  elif style=='a3':
   # oversized lotus insignia, distinctive contrasting band and scuffed paint.
   cx=x0+w*.47;cy=y0+h*.47;s=min(w*.24,h*.40)
   d.polygon([(cx,cy+s),(cx-s,cy),(cx-s,cy-s*.65),(cx-s*.45,cy-s*.34),(cx,cy-s),(cx+s*.45,cy-s*.34),(cx+s,cy-s*.65),(cx+s,cy)],fill=c2+(255,),outline=c3+(255,))
   d.line([(x0+w*.84,y0+2),(x0+w*.84,y1-3)],fill=c2+(255,),width=4)
   d.line([(x0+w*.93,y0+2),(x0+w*.93,y1-3)],fill=c3+(255,),width=2)
  elif style=='b1':
   # hand-cut lacquer paint waves, dark strokes in the native face plane.
   for i in range(3):
    yy=y0+5+i*max(4,h//4)
    d.line([(x0+4,yy),(x0+w*.40,yy-2),(x0+w*.72,yy+2),(x1-4,yy-1)],fill=c3+(255,),width=2)
    d.line([(x0+5,yy+1),(x0+w*.4,yy-1)],fill=c2+(195,),width=1)
  elif style=='b2':
   d.polygon([(x0+4,y0+4),(x0+w*.32,y0+4),(x0+w*.58,y1-4),(x0+w*.31,y1-4)],fill=c3+(255,))
   d.polygon([(x0+w*.66,y0+4),(x0+w*.84,y0+4),(x1-3,y1-4),(x0+w*.85,y1-4)],fill=c3+(255,))
   d.line([(x0+w*.33,y0+4),(x0+w*.58,y1-4)],fill=c2+(255,),width=2)
  elif style=='c1':
   # Contrasting blue-grey woven herringbone decoration.
   for i in range(-1,4):
    x=x0+i*max(9,w//4)
    d.line([(x,y0+3),(x+8,y0+h*.5),(x,y1-4)],fill=c2+(245,),width=2)
  elif style=='c2':
   # Oversized graphic zig-zag, flat paint only, clipped to native art.
   d.polygon([(x0+2,y0+3),(x0+w*.28,y0+3),(x0+w*.54,y0+h*.51),(x0+w*.70,y0+4),(x1-3,y0+4),(x0+w*.55,y1-4),(x0+w*.27,y0+h*.52),(x0+3,y1-4)],fill=c3+(255,))
   d.line([(x0+4,y0+4),(x0+w*.53,y0+h*.55),(x0+w*.82,y0+3)],fill=c2+(225,),width=2)
  elif style=='c3':
   # An abstract star-shaped insignia, bronze corner marks.
   cx=x0+w*.49;cy=y0+h*.46;s=min(w*.24,h*.40)
   d.polygon([(cx,cy-s),(cx+s*.28,cy-s*.24),(cx+s,cy),(cx+s*.28,cy+s*.25),(cx,cy+s),(cx-s*.28,cy+s*.25),(cx-s,cy),(cx-s*.28,cy-s*.24)],fill=c2+(255,),outline=c3+(255,))
   d.line([(x0+3,y0+3),(x1-3,y0+3)],fill=c3+(255,),width=3)
   d.line([(x0+3,y1-4),(x1-3,y1-4)],fill=c2+(255,),width=2)
  else:
   # dark lacquer and a painted bronze insignia with red edge accents.
   cx=x0+w*.52;cy=y0+h*.46;s=min(w*.22,h*.37)
   d.polygon([(cx,cy-s),(cx+s,cy),(cx,cy+s),(cx-s,cy)],fill=c2+(255,),outline=c3+(255,))
   d.polygon([(cx,cy-s*.55),(cx+s*.40,cy),(cx,cy+s*.55),(cx-s*.4,cy)],fill=c0+(255,))
   d.line([(x0+5,y0+3),(x1-4,y0+3)],fill=c3+(255,),width=3)
   d.line([(x0+5,y1-4),(x1-4,y1-4)],fill=c2+(255,),width=2)
 # Clip every painted pixel to native opaque non-ink surface and to exact original alpha.
 la=np.array(layer);la[:,:,3]=np.where((a[:,:,3]>180)&(lum>45),la[:,:,3],0)
 result=Image.fromarray(out);result.alpha_composite(Image.fromarray(la));result.putalpha(im.getchannel('A'))
 assert result.size==im.size and np.array_equal(np.array(result.getchannel('A')),a[:,:,3])
 return result

if __name__=="__main__":
 out=R/'assets/weapons/finishes';out.mkdir(exist_ok=True)
 for key in PANELS:
  styles=['a1','a2','a3','b1','b2','b3']
  if key in ['ithaca_37','m16a1']:styles+=['c1','c2','c3']
  for style in styles:variant(key,style).save(out/f'{key}_{style}.png',optimize=True)
 print('Generated',len(list(out.glob('*.png'))),'decorative images, all native alpha silhouettes identical.')
