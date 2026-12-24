"""Seamless, muted, native vector ground tiles and shoreline props.
Preserve the actual terrain splat/seed, map geometry and collision paths.
"""
from pathlib import Path
import math,random,io,gzip
from PIL import Image
import cairosvg
R=Path(__file__).resolve().parents[1];A=R/'assets';V=R/'art_source/vector';
def P(d,f,stroke='none',sw=0,op=1):return f'<path d="{d}" fill="{f}" stroke="{stroke}" stroke-width="{sw}" opacity="{op}" stroke-linejoin="round" stroke-linecap="round"/>'
def poly(ps,f,stroke='none',sw=0,op=1):return P('M'+' L'.join(f'{x:.2f} {y:.2f}' for x,y in ps)+' Z',f,stroke,sw,op)
def svg(w,h,body):return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{body}</svg>'
def render(rel,s):
 p=A/rel;master=V/(rel+'.svgz');master.parent.mkdir(parents=True,exist_ok=True)
 with gzip.open(master,'wt') as f:f.write(s)
 im=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=s.encode()))).convert('RGBA');im.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(p,optimize=True)
def wrap(body,w,h):return ''.join(f'<g transform="translate({dx} {dy})">{body}</g>' for dx in [-w,0,w] for dy in [-h,0,h])
for i,(kind,base,facets,stone) in enumerate([
 ('grass','#788447',['#6e7943','#77834b','#828d50','#687843','#847e49'],'#515b32'),
 ('moss','#657349',['#596940','#71804e','#697448','#75804a','#546141'],'#414f35'),
 ('mud','#8a7352',['#806a4d','#947c57','#776347','#8e7654','#9d8662'],'#61543d'),
 ('silt','#a1936e',['#978864','#b0a078','#9e8d64','#ae996f','#89815f'],'#6d624a')]):
 r=random.Random(44+i);body='';w=h=512
 # Large gentle mottling, not sharp repeated illustrations.
 for j in range(38):
  x=r.uniform(0,w);y=r.uniform(0,h);rad=r.uniform(16,56);np=r.randint(5,9);pts=[(x+math.cos(k*math.tau/np)*rad*r.uniform(.64,1.08),y+math.sin(k*math.tau/np)*rad*r.uniform(.55,.95)) for k in range(np)];body+=poly(pts,r.choice(facets),op=r.uniform(.30,.72))
 # Sparse soil grain, small dry leaf shapes, some tiny rock gravel.
 for j in range(58):
  x=r.uniform(0,w);y=r.uniform(0,h);s=r.uniform(1.3,4.0);body+=poly([(x-s,y),(x-.2*s,y-s*.65),(x+s,y-.3*s),(x+s*.5,y+s*.5)],stone,op=r.uniform(.16,.42))
 for j in range(13):
  x=r.uniform(0,w);y=r.uniform(0,h);s=r.uniform(3.0,6.2)
  if kind in ['grass','moss']:
   body+=P(f'M{x-s} {y} l{s*.8} {-s*1.1} l{s*.2} {s*.9} l{s*.7} {-s*.75} l{-s*.2} {s*1.0}Z',stone,op=.40)
  else:body+=P(f'M{x-s} {y} l{s} {-s*.55} {s*.9} {s*.34}', 'none',stone,.8,.40)
 render(f'missions/terrain/{kind}.png',svg(w,h,f'<rect width="{w}" height="{h}" fill="{base}"/>'+wrap(body,w,h)))
# Full opaque water tile, every pixel has a green-blue base. Reflections
# remain shader driven by moonlight and actual local lights.
w,h=512,256;r=random.Random(82);body=''
for j in range(32):
 x=r.uniform(0,w);y=r.uniform(0,h);l=r.uniform(12,65);hh=r.uniform(2,7)
 body+=poly([(x-l,y),(x-l*.35,y-hh*.7),(x+l*.62,y-hh*.33),(x+l,y+hh*.24),(x+l*.44,y+hh),(x-l*.65,y+hh*.4)],r.choice(['#376b62','#3f7468','#315f59','#2a5b56']),op=.40)
for j in range(30):
 x=r.uniform(0,w);y=r.uniform(0,h);l=r.uniform(5,23)
 body+=P(f'M{x-l*.5} {y} q{l*.3} {-r.uniform(.7,1.8)} {l} 0','none','#79a091',r.uniform(.65,1.4),r.uniform(.20,.45))
render('missions/terrain/river_water.png',svg(w,h,f'<rect width="{w}" height="{h}" fill="#35665d"/>'+wrap(body,w,h)))
# Road art has transparency on the actual side edges, never along travel.
body=P('M0 25 L64 18 115 24 173 17 232 24 277 19 339 27 401 20 464 26 512 25 L512 231 462 234 399 227 338 236 278 229 231 235 173 229 116 238 63 231 0 231 Z','#a18460')+P('M0 44 L64 38 116 45 172 37 232 46 278 39 339 48 400 39 464 46 512 44 L512 211 465 216 400 208 340 217 278 210 231 216 173 207 116 218 63 210 0 211 Z','#ab8d67')
r=random.Random(69)
for i in range(56):
 x=r.uniform(0,w);y=r.uniform(47,207);s=r.uniform(1.7,5.8);body+=poly([(x-s,y),(x+s*.4,y-s*.4),(x+s,y+.4*s),(x-.6*s,y+.5*s)],r.choice(['#836849','#927454','#b99b73']),op=.55)
render('missions/terrain/dirt_road.png',svg(512,256,body))
# Readable real shoreline sprites, same procedural placement and rotation.
for name,flowers in [('lily',False),('lily_flower',True)]:
 body=P('M31 33 L56 18 65 31 59 47 45 58 26 60 11 50 5 35 12 20 27 10 43 12 31 33Z','#697e3d','#303d24',3)+P('M31 33 L12 20 27 10 43 12 31 33 11 50 26 60 45 58Z','#82934e','#4c6235',1.8)+P('M31 33 L53 43 45 59 M31 33 12 36','none','#b0b875',1.8)
 if flowers:body+=poly([(32+math.cos(i*math.tau/12)*(13 if i%2==0 else 6),34+math.sin(i*math.tau/12)*(11 if i%2==0 else 6)) for i in range(12)],'#e5bfc4','#694d63',1.6)+P('M28 34 32 29 37 34 32 39Z','#e7c77f','#806842',1.3)
 (A/f'missions/foliage/{name}.svg').write_text(svg(70,70,body))
body=''
for x,y,k in [(13,55,-1),(27,40,-1),(42,61,1),(57,29,1),(70,48,1),(33,13,-1)]:
 body+=P(f'M40 86 Q{x} {y+21} {x} {y} Q{x+9*k} {y+25} 45 86Z','#5d7135','#344727',1.6)+P(f'M41 82 Q{x} {y+23} {x} {y+2}','none','#a0aa62',1.3)
for x,y in [(31,17),(56,31)]:body+=P(f'M{x} 83 L{x} {y}', 'none','#48542e',2.2)+P(f'M{x-3} {y} l5 -2 2 12 -6 3Z','#785334','#3f3523',1.6)
(A/'missions/foliage/reeds.svg').write_text(svg(86,92,body))
print('Native seamless ground, river, road, lotus leaves and reed sprites')
