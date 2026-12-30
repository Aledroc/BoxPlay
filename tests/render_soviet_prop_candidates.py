import os, io, pathlib
from PIL import Image, ImageDraw, ImageFont
import cairosvg
root=pathlib.Path('.')
cand=root/'assets/factions/soviet/prop_candidates'
out=pathlib.Path(os.environ['RUNNER_TEMP'])
rows=[('КЕДР','kedr.svg','m14.png',42),('ВИХРЬ','vihr.svg','m3_grease_gun.png',34),('РЯБЬ','ryab.svg','m1911.png',24),('БАСТИОН','bastion.svg','m60.png',46),('ВЫМПЕЛ','vympel.svg','sw_model_10.png',24)]
def load_svg(p): return Image.open(io.BytesIO(cairosvg.svg2png(url=str(p)))).convert('RGBA')
def crop(im): return im.crop(im.getbbox()) if im.getbbox() else im
def place(canvas,im,x,y,w,maxh):
    im=crop(im)
    h=max(1,round(im.height*w/im.width));w2=w
    if h>maxh: w2=max(1,round(w*maxh/h));h=maxh
    im=im.resize((w2,h),Image.Resampling.LANCZOS)
    canvas.alpha_composite(im,(x+(w-w2)//2,y+(maxh-h)//2))
def text(d,xy,s,size=22):
    d.text(xy,s,font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',size),fill='#e8d1a0')
board=Image.new('RGBA',(1400,1050),'#1c251a');d=ImageDraw.Draw(board)
text(d,(25,18),'BLACK LOTUS / ДЕКОРАТИВНЫЕ ИГРОВЫЕ СПРАЙТЫ — ЭСКИЗЫ',25)
text(d,(180,55),'ОРИГИНАЛЫ · held_hd',22);text(d,(665,55),'НОВЫЕ ЭСКИЗЫ',22);text(d,(1110,55),'РАВНЫЙ РАЗМЕР 1:1',19)
for i,(label,native_name,ref_name,sz) in enumerate(rows):
    y=94+i*180
    d.rectangle((15,y,1385,y+165),fill='#817555',outline='#c0b087',width=2)
    d.rectangle((125,y+8,615,y+157),fill='#8b7b55',outline='#665b3c',width=1)
    d.rectangle((625,y+8,1085,y+157),fill='#8b7b55',outline='#665b3c',width=1)
    text(d,(27,y+65),label,19)
    native=Image.open(root/'assets/weapons/held_hd'/ref_name).convert('RGBA')
    candidate=load_svg(cand/native_name)
    # Both illustrations use exactly the same enlarged opaque width barring aspect fit.
    place(board,native,165,y+12,410,142)
    place(board,candidate,650,y+12,410,142)
    text(d,(1100,y+14),f'{sz} px visible width',14)
    place(board,native,1115,y+33,sz,45);place(board,candidate,1255,y+33,sz,45)
    text(d,(1102,y+109),'ОРИГ.',14);text(d,(1244,y+109),'ЭСКИЗ',14)
board.convert('RGB').save(out/'prop_style.jpg',quality=94)
