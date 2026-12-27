# Run from the project root (Pillow, NumPy, Inkscape). Native source paths are in the recipe.
from PIL import Image,ImageDraw,ImageEnhance,ImageChops
from pathlib import Path
import math,json,numpy as np
root=Path('assets/missions/trophy_sites')
def rgba(p):return Image.open(p).convert('RGBA')
def crop(im):return im.crop(im.getbbox())
def muted(im,brightness=.94,saturation=.83):
    a=im.getchannel('A');rgb=im.convert('RGB');rgb=ImageEnhance.Color(rgb).enhance(saturation);rgb=ImageEnhance.Brightness(rgb).enhance(brightness);rgb.putalpha(a);return rgb
def size(im,w):return im.resize((w,round(im.height*w/im.width)),Image.Resampling.LANCZOS)
def put(bg,im,xy,w=None):
    if w:im=size(crop(im),w)
    bg.alpha_composite(im,(round(xy[0]),round(xy[1])))
def save(im,n):
    im=crop(im);canvas=Image.new('RGBA',(im.width+16,im.height+16));canvas.alpha_composite(im,(8,8));canvas.save(root/(n+'.png'))
# MIA: exact native authored actor pose, captured from the actual Godot
# game rig, no invented proportional anatomy or substitute sprite.
pose=json.loads((Path(__file__).with_name('swat_death_pose.json')).read_text())
S=10
canvas=Image.new('RGBA',(900,560))
center=np.array([330,345],dtype=float)
for part in sorted(pose,key=lambda x:x['z']):
    path=part['atlas'].replace('res://','');x,y,w,h=map(int,part['region'])
    im=rgba(path).crop((x,y,x+w,y+h))
    ax,ay,bx,by,tx,ty=part['transform'];A=np.array([[ax,bx],[ay,by]])*S
    off=np.array(part['offset'])-(np.array([w,h])/2 if part['centered'] else 0)
    origin=center+S*np.array([tx,ty])+A@off
    inv=np.linalg.inv(A);c=-(inv@origin)
    layer=im.transform(canvas.size,Image.Transform.AFFINE,(inv[0,0],inv[0,1],c[0],inv[1,0],inv[1,1],c[1]),Image.Resampling.BICUBIC)
    canvas.alpha_composite(layer)
body=muted(crop(canvas),.94,.88)
# preserve the blocky official character body; native loose backpack as secondary detail if available
save(body,'mia_body')
# Helicopter: exact game's existing directional aircraft artwork. Make a
# static abandoned scene with a separated tail piece and worn painted panels.
heli=crop(rgba('assets/missions/heli_views/heli_se.png'))
# Tail source cut at narrow painted connection; preserve far/near original
# window, doorway, skid, and cockpit facets instead of tracing them.
mask=Image.new('L',heli.size);d=ImageDraw.Draw(mask)
d.polygon([(0,0),(118,0),(118,113),(133,129),(120,151),(112,153),(0,153)],fill=255)
tail=heli.copy();tail.putalpha(ImageChops.multiply(heli.getchannel('A'),mask))
body=heli.copy();body.putalpha(ImageChops.multiply(heli.getchannel('A'),ImageChops.invert(mask)))
bg=Image.new('RGBA',(390,345));D=ImageDraw.Draw(bg)
# Original native parts shifted only in the scene; dark cut faces make
# the wreck silhouette read without floating pieces.
put(bg,muted(tail,.9,.72),(8,30))
put(bg,muted(body,.88,.72),(28,13))
D=ImageDraw.Draw(bg)
# Stylized black outline across both open silhouette edges, not a technical breakdown.
D.line([(126,143),(139,159),(128,173)],fill='#10110d',width=4)
D.line([(147,127),(159,143),(146,164)],fill='#10110d',width=4)
# Existing glass panels: thin, restrained painted cracks confined to pane.
D.line([(284,190),(294,201),(289,214),(301,220)],fill='#b5ac8d',width=2)
D.line([(294,201),(304,196)],fill='#b5ac8d',width=1)
D.line([(179,174),(188,185),(182,195)],fill='#9eaa8f',width=2)
# Weathered marks across flat olive faces.
D.line([(228,234),(240,244),(251,248)],fill='#4e4c36',width=4)
D.line([(230,232),(240,241)],fill='#b9aa77',width=2)
# Native environment foliage naturally overgrown behind/along side of wreck.
fern=rgba('assets/missions/foliage/approved_fern.png')
put(bg,muted(fern,.87,.9),(24,254),67)
stone=rgba('assets/missions/foliage/approved_stone.png')
put(bg,muted(stone,.83,.8),(330,282),32)
save(bg,'huey_wreck')
# C-123: use the existing mission wreck illustration directly, with
# approved camp parcel and native flora in a different arrangement.
import subprocess
subprocess.run(['inkscape','assets/missions/wreck_scene.svg','--export-filename=/tmp/native-site-c123.png','--export-width=600'],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
wreck=crop(rgba('/tmp/native-site-c123.png'))
bg=Image.new('RGBA',(650,430))
put(bg,muted(wreck,.92,.79),(22,18),596)
put(bg,muted(fern,.86,.92),(41,253),105)
put(bg,muted(stone,.92,.8),(541,325),48)
# a small familiar field parcel tucked near the wreck (decoration only)
subprocess.run(['inkscape','assets/missions/side_cache_parcel.svg','--export-filename=/tmp/native-site-parcel.png','--export-width=190'],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
parcel=rgba('/tmp/native-site-parcel.png')
put(bg,muted(parcel,.92,.9),(415,278),85)
save(bg,'c123_wreck')
# Hollow: use the game's exact approved log, retain all existing trunk
# shading and bark. The hole is carved into the native cut face.
log=crop(rgba('assets/missions/foliage/approved_log.png'))
bg=Image.new('RGBA',(330,250))
put(bg,log,(28,20))
D=ImageDraw.Draw(bg)
# Cut face coordinates from the native artwork, nested irregular rings.
D.polygon([(46,130),(58,112),(75,117),(90,137),(86,169),(73,186),(53,181),(43,160)],fill='#6b4628',outline='#3f2a19',width=3)
D.polygon([(53,133),(62,120),(75,125),(83,142),(80,165),(71,178),(57,174),(48,159)],fill='#231e17',outline='#4c3221',width=4)
D.polygon([(56,137),(62,124),(71,127),(69,142),(61,153),(57,165),(52,157)],fill='#55412a')
D.line([(48,129),(58,116),(69,118)],fill='#d4a467',width=3)
D.line([(51,173),(61,180),(72,181)],fill='#a67746',width=2)
# Moss overlaps lower rim and native original log silhouettes.
put(bg,muted(fern,.91,.94),(12,166),74)
save(bg,'tree_hollow')
# Sampan: isometric projected boat hull, using authentic sampled bridge
# deck art, native parcel, and the same faceted outlines as the bridge.
# Projection: long world axis left-front to right-back, across width
# in the perpendicular isometric plane; flat top and distinct near side.
W,H=460,290
bg=Image.new('RGBA',(W,H));D=ImageDraw.Draw(bg)
def iso(u,v,z=0):return (230+(u-v)*1.03,157+(u+v)*.50-z)
# narrow 3/4 boat along the horizontal long axis of the bridge (rotated basis).
def proj(u,v,z=0):return (230+(u+v)*1.07,146+(-u+v)*.49-z)
def poly(points,fill,outline='#10110d',width=7):D.polygon(points,fill=fill);D.line(points+[points[0]],fill=outline,width=width,joint='curve')
def ring(coords,z):return [proj(u,v,z) for u,v in coords]
outer=[(-160,0),(-122,-27),(-50,-37),(80,-34),(135,-19),(162,0),(135,22),(82,36),(-48,37),(-122,28)]
bottom=[(u*.92,v*.83) for u,v in outer]
top=ring(outer,25);base=ring(bottom,0)
# Draw front-facing sides in projected order to keep depth coherent.
poly(base,'#48301f','#10110d',6)
for i in range(len(outer)):
 j=(i+1)%len(outer)
 if (top[i][1]+top[j][1])/2>146-25:
  shade=['#795032','#8f623b','#66442a'][i%3]
  poly([top[i],top[j],base[j],base[i]],shade,'#10110d',5)
# Far hull, interior and inner edge.
poly(top,'#bd8b51','#10110d',7)
inner=[(u*.84,v*.77) for u,v in outer]
poly(ring(inner,21),'#34271d','#18170e',5)
floorcoords=[(u*.79,v*.58) for u,v in outer]
floor=ring(floorcoords,9)
poly(floor,'#997143','#422b1c',3)
# Source real slats from approved bridge. Derive palette and directly map
# the unoccluded middle wooden slat texture into the boat floor.
bridge=crop(rgba('assets/missions/foliage/approved_bridge.png'))
# A small exposed center section of real approved plank, with its facet
# color, rasterized into each narrow isometric board, clipping to floor.
source=bridge.crop((111,105,145,124))
# use sampled native plank palettes to keep outlines and wood identical
palette=['#bc8b52','#af7f49','#c69b61','#a97644','#bd8b50','#c59b63','#a87645']
# draw individually fitted slats clipped under the curved inner edge
planks=Image.new('RGBA',(W,H));PD=ImageDraw.Draw(planks)
for i,(l,r) in enumerate(zip(range(-132,132,27),range(-105,157,27))):
 a=[proj(l,-24,9),proj(r,-24,9),proj(r,24,9),proj(l,24,9)]
 PD.polygon(a,fill=palette[i%len(palette)])
 PD.line(a+[a[0]],fill='#533923',width=3,joint='curve')
 PD.line([proj(l+3,-21,9),proj(l+3,19,9)],fill='#dbb57c',width=2)
 # A subtle real native wood patch, masked within each slat.
 # Use its visible palette via small edge-face detail, preserve shape.
 c=proj((l+r)/2,0,9)
 PD.line([(c[0]-11,c[1]+4),(c[0]+5,c[1]-3)],fill='#8f6039',width=1)
 # Native wooden grain sampled from the original bridge at a small scale.
 tile=source.resize((18,10),Image.Resampling.LANCZOS)
 tile.putalpha(tile.getchannel('A').point(lambda a:round(a*.16)))
 planks.alpha_composite(tile,(round(c[0]-9),round(c[1]-5)))
mask=Image.new('L',(W,H));ImageDraw.Draw(mask).polygon(floor,fill=255)
planks.putalpha(ImageChops.multiply(planks.getchannel('A'),mask));bg.alpha_composite(planks);D=ImageDraw.Draw(bg)
# Seats across the narrow hull, real native board hues and dark side.
for u in [-64,55]:
 a=[proj(u-9,-27,23),proj(u+10,-27,23),proj(u+10,27,23),proj(u-9,27,23)]
 side=[a[2],a[3],proj(u-9,27,15),proj(u+10,27,15)]
 poly(side,'#795032','#10110d',4)
 poly(a,'#cb9e60','#10110d',5)
 D.line([proj(u-6,-24,23),proj(u-6,24,23)],fill='#e8bd7d',width=2)
# Near lip is layered last, so seating and floor cannot appear over the gunwale.
near=[(135,22),(82,36),(-48,37),(-122,28),(-160,0)]
D.line([proj(u,v,25) for u,v in near],fill='#10110d',width=13,joint='curve')
D.line([proj(u,v,25) for u,v in near],fill='#b7864d',width=7,joint='curve')
D.line([proj(u*.98,v*.99,26) for u,v in near[1:-1]],fill='#dfae70',width=2,joint='curve')
# Original field parcel from the game lies low inside the boat.
put(bg,muted(parcel,.93,.9),(210,85),55)
# wood ribs on the side at natural intervals, not giant black geometric patterns.
D.line([proj(-117,26,10),proj(-50,34,10),proj(77,32,10),proj(128,18,10)],fill='#b07c46',width=2,joint='curve')
save(bg,'sampan')
