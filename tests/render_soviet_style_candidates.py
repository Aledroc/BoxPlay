import os, io, pathlib, xml.etree.ElementTree as ET
from PIL import Image, ImageDraw, ImageFont
import cairosvg
root=pathlib.Path('.')
cand=root/'assets/factions/soviet/style_candidates'
out=pathlib.Path(os.environ['RUNNER_TEMP'])
def svg(path): return Image.open(io.BytesIO(cairosvg.svg2png(url=str(path)))).convert('RGBA')
def crop(im):
    bb=im.getbbox()
    return im.crop(bb) if bb else im
def place(canvas,im,box,trim=True):
    if trim: im=crop(im)
    im.thumbnail((box[2],box[3]),Image.Resampling.LANCZOS)
    canvas.alpha_composite(im,(box[0]+(box[2]-im.width)//2,box[1]+(box[3]-im.height)//2))
def text(d,xy,s,size=25,fill='#e8d1a0'):
    d.text(xy,s,font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',size),fill=fill)
# Actual first native jeep atlas frame, not icon art.
source=ET.parse(root/'assets/missions/jeep.svg').getroot()
frame=source[0][0]
ET.register_namespace('','http://www.w3.org/2000/svg')
wrapper=ET.Element('{http://www.w3.org/2000/svg}svg',{'viewBox':'0 0 144 144','width':'432','height':'432'})
wrapper.append(frame)
native_jeep=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=ET.tostring(wrapper)))).convert('RGBA')
native_heli=Image.open(root/'assets/missions/op_helicopter.png').convert('RGBA')
board=Image.new('RGBA',(1600,1390),'#1c251a');d=ImageDraw.Draw(board)
text(d,(25,18),'BLACK LOTUS / STYLE REVIEW — ENLARGED CANDIDATES, NOT FINAL ASSETS',29)
for col,name in enumerate(['side','diag_front','front','diag_back','back']):
    x=20+col*315
    text(d,(x+8,80),name,20)
    for y,prefix in [(110,'sov_dog_0'),(340,'sov_tank_0')]:
        d.rectangle((x,y,x+298,y+210),fill='#8b7b55',outline='#c0b087',width=2)
        place(board,svg(cand/f'{prefix}_{name}.svg'),(x+10,y+8,278,194))
for i,(label,im) in enumerate([('candidate aircraft',svg(cand/'sov_air_0_side.svg')),('native helicopter',native_heli),('native jeep frame',native_jeep)]):
    x=30+i*525;y=625
    d.rectangle((x,y,x+490,y+510),fill='#8b7b55',outline='#c0b087',width=2)
    text(d,(x+10,y+10),label,20)
    place(board,im,(x+20,y+48,450,430))
text(d,(25,1155),'Intended game-size draw rectangles, 1:1 pixels (not zoomed)',25)
for i,(label,im,size) in enumerate([('dog 46×34',svg(cand/'sov_dog_0_diag_front.svg'),(46,34)),('tank 94×58',svg(cand/'sov_tank_0_diag_front.svg'),(94,58)),('air 84×78',svg(cand/'sov_air_0_side.svg'),(84,78)),('native jeep frame 144×144',native_jeep,(144,144))]):
    x=30+i*390;y=1200
    d.rectangle((x,y,x+365,y+170),fill='#8b7b55',outline='#c0b087',width=2)
    text(d,(x+8,y+6),label,17)
    im=im.resize(size,Image.Resampling.LANCZOS)
    board.alpha_composite(im,(x+(365-size[0])//2,y+22+(140-size[1])//2))
board.convert('RGB').save(out/'style_units.jpg',quality=90)
board=Image.new('RGBA',(1500,1700),'#1c251a');d=ImageDraw.Draw(board)
text(d,(30,20),'Native campaign board (reference)',30)
place(board,Image.open(root/'assets/missions/op_island_map.jpg').convert('RGBA'),(30,65,1440,810),False)
text(d,(30,875),'Northern region candidate — independently drawn',30)
place(board,svg(cand/'region_map.svg'),(30,925,1440,755),False)
board.convert('RGB').save(out/'style_map.jpg',quality=90)

# Art-only articulated dog pose proof; all SVG layers are original art.
walk=[]
views=['side','diag_front','front','diag_back','back']
for f in range(8):
    frame=Image.new('RGBA',(1250,310),'#1c251a')
    draw=ImageDraw.Draw(frame)
    text(draw,(20,12),f'Articulation candidate / trotting pose {f+1}/8',24)
    for i,view in enumerate(views):
        x=15+i*248
        draw.rectangle((x,50,x+235,245),fill='#8b7b55',outline='#c0b087',width=2)
        text(draw,(x+4,53),view,18)
        im=svg(cand/'frames'/f'dog_{view}_{f}.svg')
        im=im.resize((200,142),Image.Resampling.LANCZOS)
        frame.alpha_composite(im,(x+17,86))
        small=im.resize((46,34),Image.Resampling.LANCZOS)
        frame.alpha_composite(small,(x+94,257))
    walk.append(frame.convert('RGB'))
walk[0].save(out/'style_walk.gif',save_all=True,append_images=walk[1:],duration=105,loop=0,disposal=2)
strip=Image.new('RGB',(1250,310*4),'#1c251a')
for i,f in enumerate([0,2,4,6]): strip.paste(walk[f],(0,i*310))
strip.save(out/'style_walk.jpg',quality=90)

# Art-only articulated dog pose proof; all SVG layers are original art.
walk1=[]
views=['side','diag_front','front','diag_back','back']
for f in range(8):
    frame=Image.new('RGBA',(1250,310),'#1c251a')
    draw=ImageDraw.Draw(frame)
    text(draw,(20,12),f'Coat variant 1 / trotting pose {f+1}/8',24)
    for i,view in enumerate(views):
        x=15+i*248
        draw.rectangle((x,50,x+235,245),fill='#8b7b55',outline='#c0b087',width=2)
        text(draw,(x+4,53),view,18)
        im=svg(cand/'frames'/f'dog_1_{view}_{f}.svg')
        im=im.resize((200,142),Image.Resampling.LANCZOS)
        frame.alpha_composite(im,(x+17,86))
        small=im.resize((46,34),Image.Resampling.LANCZOS)
        frame.alpha_composite(small,(x+94,257))
    walk1.append(frame.convert('RGB'))
walk1[0].save(out/'style_walk1.gif',save_all=True,append_images=walk1[1:],duration=105,loop=0,disposal=2)
strip=Image.new('RGB',(1250,310*4),'#1c251a')
for i,f in enumerate([0,2,4,6]): strip.paste(walk1[f],(0,i*310))
strip.save(out/'style_walk1.jpg',quality=90)
