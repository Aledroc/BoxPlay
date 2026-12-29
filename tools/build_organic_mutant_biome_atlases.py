"""Original native vector redraws for Spitter and Swamper.
All parts authored in the existing atlas region coordinates. No donor pixels.
"""
from pathlib import Path
import tempfile, subprocess, json, argparse
from concurrent.futures import ThreadPoolExecutor
from PIL import Image,ImageOps
ROOT=Path(__file__).resolve().parents[1]
SKINS=ROOT/'assets/characters/skeletons'
DATA=json.loads((SKINS/'index.json').read_text())['skins']
INK='#0b0c08';BONE='#a5a18a';SH='#77765e';HI='#c6bc9d';SCR='#e4d7b4'
BIOMES=('jungle','rice_paddy','swamp','rocks')
# Native palette: shade, main face, broad facet, dark seam.
PAL={'jungle':('#3f4930','#6c7450','#a2a27a','#292d20'),
     'rice_paddy':('#5c5135','#97835a','#c5b68b','#423721'),
     'swamp':('#394e3d','#697e5b','#9caa7c','#2c3529'),
     'rocks':('#595a49','#86816a','#c1b394','#3b3a31')}
class Vector:
 def __init__(self):self.paths=[]
 def p(self,d,f,w=6,stroke=INK):self.paths.append(f'<path d="{d}" fill="{f}" stroke="{stroke if w else "none"}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>')
 def f(self,d,c):self.p(d,c,0)
 def l(self,d,c=INK,w=3.5):self.p(d,'none',w,c)
 def out(self,size,mirror=False):
  w,h=size;body=''.join(self.paths)
  if mirror:body='<g transform="translate(100 0) scale(-1 1)">'+body+'</g>'
  svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 100 100" preserveAspectRatio="none">{body}</svg>'
  with tempfile.TemporaryDirectory(prefix='lotus-mutant-') as td:
   fp=Path(td)/'part.svg';fp.write_text(svg);png=fp.with_suffix('.png')
   subprocess.run(['inkscape',str(fp),'--export-type=png','--export-filename='+str(png),'--export-width='+str(w*4),'--export-height='+str(h*4)],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,check=True)
   return Image.open(png).convert('RGBA').resize(size,Image.Resampling.LANCZOS)
def tongue(c,flat=False,side=False):
 p,f,l=c.p,c.f,c.l
 if flat:
  p('M41 62 62 62 64 76 58 83 58 93 51 98 44 93 44 80 37 74Z','#9a6386',5)
  f('M46 66 57 66 59 75 54 83 54 92 49 93 48 81 42 73Z','#c28eae')
  l('M49 70 53 76 50 86','#69455e',2.4)
 elif side:
  p('M76 58 86 65 88 77 84 85 85 94 79 98 73 93 74 83 79 76 70 67Z','#9a6386',5)
  f('M79 65 82 69 83 76 79 84 80 93 76 92 78 82 81 75Z','#c28eae')
 else:
  p('M57 64 73 58 82 63 Q88 67 86 78 L81 87 Q82 97 76 98 Q69 99 68 93 L70 81 64 74 54 71Z','#996387',5.3)
  f('M60 66 73 63 81 70 81 78 77 86 77 93 72 93 74 80 68 72Z','#c28eae')
  l('M65 67 76 72 77 80','#68475f',2.7)
def spitter_head(c,b,d):
 p,f,l=c.p,c.f,c.l;sh,body,hi,dark=PAL[b];rear=d>=5;flat=d in (2,6)
 # Cube of the original skull, recessed mouth and protruding tongue only
 # in forward views. The rear quarter carries only a small side glimpse.
 if flat:
  p('M12 18 30 5 70 5 88 18 91 67 76 80 26 80 9 67Z',SH if rear else BONE,6.7)
  p('M12 18 30 5 70 5 88 18 70 29 30 29Z',HI,5.3)
  f('M17 25 30 34 31 73 16 65Z',SH)
  if not rear:
   p('M25 42 39 42 39 55 25 55Z',INK,0);p('M61 42 75 42 75 55 61 55Z',INK,0)
   p('M33 59 68 59 68 76 33 76Z',INK,3.8);tongue(c,True)
 else:
  seam=62 if d==0 else 42
  p(f'M7 22 56 5 91 19 92 63 79 70 68 80 {seam} 86 8 68Z',SH if rear else BONE,6.5)
  p(f'M7 22 56 5 91 19 {seam} 36Z',HI,5.3)
  p(f'M7 22 {seam} 36 {seam} 86 8 68Z',SH,5)
  f(f'M14 30 {seam-7} 40 {seam-7} 77 14 65Z','#8d896d')
  if not rear:
   if d==0:p('M70 42 82 39 82 53 70 56Z',INK,0);p('M69 62 88 56 88 72 71 76Z',INK,4);tongue(c,side=True)
   else:p('M49 44 61 40 61 54 49 58Z',INK,0);p('M73 36 85 32 85 46 73 50Z',INK,0);p('M56 61 81 53 84 73 60 81Z',INK,4);tongue(c)
  elif d==5:
   p('M13 68 22 75 23 84 19 90 14 86Z','#916180',3.3)
 if b=='jungle':
  # Moss occupies scalp and ragged side, not a helmet borrowed from a hero.
  p('M8 22 26 13 40 12 38 26 28 35 26 48 18 42 13 54 7 45Z',body,4.8)
  f('M13 23 28 17 34 17 27 27 19 32 12 43Z',hi)
  p('M11 18 8 9 20 5 31 12 33 19Z',sh,3.7);l('M14 12 29 17',SCR,2.4)
 elif b=='rice_paddy':
  # Tied shredded head cloth and dark angular hair underneath.
  p('M8 22 29 28 55 16 90 18 90 31 57 28 29 42 8 34Z',body,4.6)
  f('M13 24 29 31 56 20 85 21 85 26 57 24 29 37 13 32Z',hi)
  p('M8 33 3 43 13 53 18 43 26 51 25 35Z',sh,3.6)
 elif b=='swamp':
  p('M8 21 28 12 44 12 40 26 35 37 37 46 28 47 24 61 17 53 12 66 8 55Z',sh,4.6)
  f('M13 23 28 17 38 16 32 27 27 39 26 48 20 47 14 54Z',body)
  l('M15 27 25 21 M15 35 25 29 M16 43 24 37',SCR,3)
 else:
  # Pale cracked top and one crumbling stone-like fungal plate.
  p('M10 20 28 12 43 11 50 20 43 30 27 37 12 33Z',hi,4.1)
  l('M29 15 33 20 28 25 35 29',dark,2.8)
  p('M14 39 26 34 31 45 26 55 15 53Z',body,3.3)
 if not flat and b!='swamp':l('M13 40 26 30 M13 49 26 39 M14 57 25 49',SCR,3.3)
def spitter_torso(c,b,d):
 p,f,l=c.p,c.f,c.l;sh,body,hi,dark=PAL[b];rear=d>=5;flat=d in (2,6)
 # The spitter's abdomen is a unique volume. Four profiles are distinct
 # growth geometry and garments, not color variants.
 p('M15 24 28 9 54 5 76 13 89 33 79 49 87 63 89 81 77 94 49 98 20 88 9 66 11 46Z',sh,6.8)
 if rear and d==6:
  p('M13 26 29 12 50 6 72 13 86 26 80 48 89 64 82 82 70 95 59 86 49 98 37 87 26 94 12 81 16 64 8 47Z',dark,5.8)
  f('M19 27 31 17 49 12 70 18 80 28 70 43 54 37 45 50 31 42 19 48Z',body)
  l('M18 29 36 18 M16 38 33 29 M17 46 31 38',SCR,3.2)
  if b=='jungle':p('M33 46 44 36 55 48 48 68 56 84 43 90 33 72Z',body,4.2)
  elif b=='rice_paddy':p('M22 42 38 39 47 68 35 82 20 69Z',hi,4)
  elif b=='swamp':p('M50 38 66 32 76 49 72 72 59 85 49 74Z',body,4)
  else:p('M54 43 73 37 78 50 66 62 57 59Z',hi,4.2)
  return
 # near/front abdomen, back-quarter partially obscures left side.
 if flat:
  belly='M18 47 32 36 66 37 82 50 90 68 85 85 71 95 49 98 28 91 13 76Z'
 elif rear:
  belly='M10 58 22 43 39 42 54 58 57 81 43 94 22 89 12 77Z'
 else:
  belly='M45 42 65 35 82 45 94 60 94 77 84 91 65 98 40 91 31 77 34 57Z'
 if b=='jungle':
  p(belly,'#9b9873',5.5);f('M42 56 61 43 79 48 88 62 84 77 70 87 48 82Z' if not flat and not rear else 'M25 53 44 44 65 53 68 72 51 86 28 79Z',HI)
  # two bulging polygons and a ragged growth rim
  for shape in ('M57 58 61 52 68 51 73 57 72 63 67 68 61 69 56 64Z','M76 70 80 65 84 64 89 71 87 77 81 80 76 79 73 75Z','M44 76 48 70 54 69 61 77 60 82 54 86 48 84Z') if not rear else ('M25 59 34 54 40 62 36 70 27 68Z',):
   p(shape,'#916b85',2.8)
  p('M18 26 30 11 50 6 70 12 85 29 73 38 63 29 51 46 43 35 31 48 23 38 13 54 9 44Z',body,5.9)
  f('M22 24 32 15 49 12 67 16 77 29 62 27 49 37 40 28 25 37Z',hi)
  p('M12 54 22 44 30 49 25 66 35 83 26 91 17 77 9 69Z',sh,4)
 elif b=='rice_paddy':
  p(belly,'#9c9274',5.5)
  f('M43 57 63 43 81 50 89 64 83 78 69 89 48 81Z' if not rear and not flat else 'M24 52 41 45 64 54 68 72 51 85 28 78Z',HI)
  # uneven cloth strip pulled over one side, three large spots.
  p('M12 27 28 11 50 7 70 16 81 30 72 42 58 33 46 45 38 37 26 53 15 46 9 60Z',body,5.8)
  p('M20 21 36 12 50 11 66 19 69 32 54 34 45 27 30 38 20 34Z',hi,3.3)
  p('M13 49 31 42 38 50 33 66 41 83 30 90 21 79 12 77Z',sh,4.4)
  l('M19 59 31 54 M21 68 34 63 M26 76 37 71',hi,3)
  for shape in ('M52 56 62 53 68 62 62 70 52 66Z','M72 73 83 70 87 79 79 88 70 84Z') if not rear else ('M25 67 35 61 40 69 35 78 24 75Z',):
   p(shape,'#875d7d',2.8)
 elif b=='swamp':
  # Lobed, wet pustule clusters instead of a single circular pad.
  p(belly,'#88916c',5.5)
  p('M51 47 68 41 82 49 89 62 83 75 71 79 58 70 45 71 39 58Z' if not rear and not flat else 'M24 48 41 40 60 48 68 63 60 77 45 80 29 70Z','#a0a37c',3.5)
  p('M60 71 69 67 77 68 87 76 85 83 80 90 68 95 59 91 54 85 54 77Z' if not rear and not flat else 'M17 66 31 60 46 70 43 86 29 92 16 80Z','#827084',3.8)
  for shape in ('M53 55 56 50 60 49 66 52 68 56 64 62 56 64 52 60Z','M75 55 80 55 84 58 85 64 82 69 77 72 71 65 71 59Z') if not rear else ('M25 58 32 54 39 59 35 67 26 66Z',):
   p(shape,'#916b85',2.8)
  p('M12 24 29 10 54 6 73 13 86 28 72 38 65 28 53 43 47 36 39 58 29 45 22 61 12 49 8 39Z',body,5.8)
  p('M22 35 31 24 40 31 34 46 37 64 26 75 20 64 22 49 14 45Z',sh,4)
  l('M26 39 32 30 M25 48 31 40 M25 59 29 51',SCR,3)
 else:
  # Drier rock-encrusted abdomen: large dark facets, several pale plates.
  p(belly,'#8e8874',5.5)
  f('M44 54 65 42 81 51 89 65 80 80 63 89 48 78Z' if not rear and not flat else 'M24 51 43 44 64 52 66 72 49 84 26 78Z',HI)
  p('M50 57 54 52 64 49 72 52 75 58 72 67 65 71 58 72 50 65Z' if not rear and not flat else 'M24 56 35 50 46 58 43 68 30 73 23 66Z',hi,3.8)
  p('M69 78 72 72 78 69 85 70 88 76 86 84 80 89 75 91 70 86Z' if not rear and not flat else 'M26 77 39 67 47 74 42 85 32 91Z','#86657c',3.3)
  l('M60 57 64 61 60 66',dark,2.8)
  p('M12 26 31 10 54 6 73 16 88 30 74 42 59 32 49 47 39 35 28 50 17 41 9 52Z',body,5.9)
  f('M20 25 32 15 54 12 70 20 79 30 61 28 49 38 39 28 24 36Z',hi)
  p('M12 54 26 46 36 57 29 68 36 83 23 91 15 79 9 70Z',dark,4.2)
 l('M16 28 28 19 M14 35 28 25 M15 43 26 34',SCR,3.2)
def spitter_limb(c,name,b,d):
 p,f,l=c.p,c.f,c.l;sh,body,hi,dark=PAL[b];left=name.endswith('left')
 if name=='pelvis':
  p('M12 14 65 5 88 18 94 42 77 58 66 45 51 78 35 58 20 89 7 56Z',dark,7.8)
  p('M11 15 30 6 70 7 90 19 82 33 50 34 18 31Z',body,5)
 elif name.startswith('upper_arm'):
  a='M28 10 58 4 81 14 92 33 78 52 63 59 71 86 54 97 29 90 18 64 8 46 18 24Z' if left else 'M18 7 47 4 75 17 85 38 76 54 90 79 74 96 48 98 34 85 39 60 17 50 8 30Z'
  p(a,BONE,8.4)
  s='M28 10 58 4 81 14 92 33 79 52 65 44 54 60 41 47 27 55 8 46 18 24Z' if left else 'M18 7 47 4 75 17 85 38 76 54 63 45 47 59 34 48 17 50 8 30Z'
  p(s,body,8)
  f('M30 15 58 9 77 18 83 30 64 27 42 31 20 43Z' if left else 'M21 13 46 9 69 20 75 33 51 28 27 42Z',hi)
  if b=='jungle':p('M23 18 32 13 41 25 34 40 24 46 15 35Z',sh,4)
  elif b=='rice_paddy':p('M16 36 42 29 76 39 65 51 41 47 20 54Z',hi,4.5)
  elif b=='swamp':p('M22 19 36 8 47 20 39 35 28 45 20 35Z',sh,4)
  else:p('M30 14 48 8 64 17 59 28 44 34 30 26Z',hi,3.7)
  if left:l('M18 28 40 15 M17 38 40 25 M20 46 35 36',SCR,3.4)
 elif name.startswith('forearm'):
  a='M33 5 91 22 62 52 76 87 48 98 18 89 7 54Z' if left else 'M10 22 69 6 76 39 90 61 77 92 46 98 14 87 22 57Z'
  p(a,BONE,8.5);f('M36 13 67 24 48 52 59 85 44 90 28 85 18 53Z' if left else 'M18 26 45 18 50 39 37 56 34 87 23 83 30 57Z',SH)
  if b=='swamp':p('M23 51 64 46 74 60 29 66Z',sh,5);l('M31 55 63 51',hi,3)
  elif b=='rocks':p('M32 46 48 40 55 54 46 65 34 60Z',hi,3.8)
 elif name.startswith('hand'):
  a='M25 11 66 5 88 22 96 58 80 77 75 65 71 90 52 96 34 93 30 80 24 89 12 76 6 52Z' if left else 'M26 6 76 13 89 32 95 60 83 85 64 94 45 94 35 88 24 76 15 81 5 55 10 29Z'
  p(a,BONE,8.3);f('M24 18 40 15 33 59 18 74 12 51Z' if left else 'M27 13 42 15 34 56 20 74 12 55 16 32Z',SH)
  l('M33 70 38 89 M55 71 58 91 M75 50 82 76' if left else 'M28 65 23 79 M50 73 46 91 M72 66 67 89',INK,7)
 elif name.startswith('thigh'):
  a='M13 19 72 6 91 28 83 55 68 53 73 85 55 97 29 89 18 65 11 47Z' if left else 'M24 7 82 21 90 43 77 58 85 83 65 98 41 92 26 72 16 49Z'
  p(a,body,8.4);p('M13 19 72 6 91 28 83 55 69 47 58 59 41 48 24 63 11 47Z' if left else 'M24 7 82 21 90 43 77 58 64 50 49 65 32 53 16 49Z',dark,7.8)
  f('M21 25 38 22 35 49 22 55Z',sh)
  if left:l('M24 64 41 54 M25 73 42 63 M27 82 42 73',SCR,3.8)
 elif name.startswith('shin'):
  a='M16 18 72 6 88 29 76 84 59 97 28 91 12 77Z' if left else 'M24 6 79 23 88 64 75 89 39 97 18 79 11 42Z'
  p(a,BONE,8);p('M16 18 72 6 88 29 76 51 65 43 50 57 38 44 21 57 12 39Z' if left else 'M24 6 79 23 88 48 73 57 59 43 43 59 26 49 11 39Z',body,7.5)
  f('M22 62 36 68 32 89 21 82Z',SH)
 elif name.startswith('foot'):
  p('M10 8 57 4 57 39 94 50 97 75 66 95 8 80 5 51Z',dark,7.6)
  p('M13 11 53 8 53 39 91 50 64 70 8 53Z',body,6)
  p('M56 45 73 40 90 50 65 60Z',hi,3)
  l('M13 61 32 47 M13 71 32 57 M13 80 29 67',SCR,4.4)
  # original spitter left and right regions always opposed, not facing-based.
 else:raise KeyError(name)
def swamper_head(c,b,d):
 p,f,l=c.p,c.f,c.l;sh,body,hi,dark=PAL[b];rear=d>=5;flat=d in (2,6)
 # Mass of roots and distinctive square head in native position.
 if flat:
  p('M23 24 40 12 60 12 77 24 79 69 65 84 35 84 21 69Z',SH if rear else BONE,6.5)
  if not rear:
   p('M31 40 43 40 43 53 31 53Z',INK,0);p('M57 40 69 40 69 53 57 53Z',INK,0);p('M36 62 64 62 64 68 36 68Z',INK,0)
 else:
  seam=62 if d==0 else 48
  p(f'M24 22 55 9 90 21 91 67 72 83 {seam} 86 24 70Z',SH if rear else BONE,6.5)
  p(f'M24 22 {seam} 37 {seam} 86 24 70Z',SH,4.8)
  if not rear:
   if d==0:p('M71 42 82 39 82 52 71 56Z',INK,0)
   else:p('M52 43 63 39 63 53 52 57Z',INK,0);p('M72 36 82 32 82 46 72 50Z',INK,0)
   p('M56 65 85 57 85 64 56 72Z',INK,0)
 # Coarse five or six heavy separate strands, angled top plane.
 if rear:
  groups=[
   'M9 34 17 14 32 5 43 14 35 29 27 43 26 68 17 84 10 68 15 48 5 44Z',
   'M29 21 43 6 58 3 63 18 55 34 47 52 49 77 37 94 27 78 35 57 27 42Z',
   'M48 18 62 5 77 10 82 25 74 43 70 65 74 83 62 98 53 82 58 64 51 45Z',
   'M71 22 84 9 95 25 92 43 96 63 90 79 77 69 80 48Z']
 elif flat:
  groups=['M7 39 15 18 29 9 43 13 38 27 25 35 24 58 18 77 22 92 11 96 6 79 12 58 5 47Z','M27 18 40 5 58 3 73 9 78 23 64 28 50 22 37 29Z','M72 15 87 17 96 35 92 53 98 69 92 84 83 94 77 79 83 62 80 40Z']
 else:
  groups=['M4 35 14 16 30 6 44 10 38 24 24 35 21 51 15 71 20 89 10 96 4 79 8 58 2 47Z','M20 20 35 5 53 3 73 10 73 23 54 26 44 31 35 49 29 69 34 85 25 98 17 84 20 66 17 47Z','M84 14 91 13 97 28 97 43 96 53 97 69 92 85 88 79 92 63 92 41Z']
 # Biome-specific independent hair silhouettes, not a color swap:
 # jungle foliage forms lobes; flooded fields have long narrow reed ribbons.
 if not rear and not flat:
  if b=='jungle':
   groups=['M3 31 16 15 31 7 39 13 29 22 38 30 25 36 31 44 20 52 24 61 12 73 4 66 8 52 2 44Z','M19 18 37 4 59 4 73 12 70 23 54 26 44 32 34 47 28 63 34 77 27 94 15 85 20 65 16 49Z','M84 13 91 13 97 29 97 43 94 50 96 68 90 84 87 77 91 60 92 40Z']
  elif b=='rice_paddy':
   groups=['M4 35 13 15 24 5 31 7 25 20 15 39 13 62 8 91 2 82 5 60 2 47Z','M16 28 29 10 43 5 52 7 43 17 36 34 30 58 29 79 20 98 15 87 19 63 17 45Z','M37 18 48 5 61 4 72 12 69 23 54 25 44 34 37 52 33 49 34 31Z','M85 13 92 18 97 33 97 49 96 76 90 85 88 80 91 59 92 40Z']
 for i,shape in enumerate(groups):
  p(shape,body if i%2==0 else sh,5.2)
 if b=='jungle':
  # Broad, serrated leaves and shorter vine hanging along face.
  p('M10 32 21 15 38 14 32 27 23 35 19 51 9 45Z',hi,3.8)
  p('M34 11 49 5 63 12 59 23 39 26Z',body,3.6)
  l('M17 40 24 24 M26 66 35 42 M42 13 54 10',SCR,3)
 elif b=='rice_paddy':
  # Narrow reeds and a ribbon of dry stalk fibers; distinct outline.
  p('M5 37 12 20 27 7 31 16 25 31 17 45 13 68 7 76 6 57Z',hi,3.7)
  p('M24 28 37 12 53 7 47 22 39 32 32 61 29 87 21 91 22 69 25 50Z',body,3.7)
  l('M14 45 23 27 M27 63 39 38 M45 15 55 10',SCR,2.9)
 elif b=='swamp':
  # Heavy wet roots with leaf-shaped bulges.
  p('M9 34 21 21 33 17 27 34 20 48 23 61 14 76 6 68 12 53Z',sh,3.8)
  p('M24 38 37 26 44 35 37 50 32 62 35 76 27 90 20 80 24 63Z',body,4)
  l('M15 34 24 24 M25 46 34 36 M27 70 31 58',hi,3.3)
 else:
  # Dry pale lichens on shortened root plates.
  p('M10 29 21 14 35 11 40 22 27 35 14 39Z',hi,3.7)
  p('M25 49 38 37 45 47 36 60 25 64Z',hi,3.5)
  l('M23 19 26 24 20 31 M34 46 37 51 30 57',dark,2.6)
 l('M11 31 23 21 M11 40 23 30 M13 49 23 40',SCR,3.1)
def cap(c,x,y,w,h,body,hi,sh,kind='round'):
 p,f,l=c.p,c.f,c.l
 # independent faceted fungus top with a dark rim, not a repeated dot.
 if kind=='shelf':
  p(f'M{x} {y+h*.4} {x+w*.25} {y} {x+w*.7} {y+h*.07} {x+w} {y+h*.5} {x+w*.76} {y+h} {x+w*.2} {y+h*.88}Z',body,3.4)
  f(f'M{x+w*.13} {y+h*.42} {x+w*.3} {y+h*.16} {x+w*.68} {y+h*.19} {x+w*.84} {y+h*.46} {x+w*.6} {y+h*.62} {x+w*.27} {y+h*.57}Z',hi)
  l(f'M{x+w*.24} {y+h*.69} {x+w*.72} {y+h*.78}',sh,2)
 else:
  p(f'M{x} {y+h*.52} {x+w*.24} {y+h*.08} {x+w*.64} {y} {x+w} {y+h*.48} {x+w*.82} {y+h*.87} {x+w*.53} {y+h} {x+w*.14} {y+h*.84}Z',body,3.5)
  f(f'M{x+w*.13} {y+h*.49} {x+w*.29} {y+h*.19} {x+w*.63} {y+h*.11} {x+w*.85} {y+h*.47} {x+w*.58} {y+h*.67} {x+w*.27} {y+h*.62}Z',hi)
def swamper_torso(c,b,d):
 p,f,l=c.p,c.f,c.l;sh,body,hi,dark=PAL[b];rear=d>=5;flat=d in (2,6)
 # Broad original infected shoulders. Organic mass with faceted trunk,
 # deliberate large projections; back has moss instead of a face.
 p('M7 28 20 12 40 5 58 4 79 13 91 29 95 49 89 62 97 76 86 91 70 98 39 96 17 86 8 68 4 47Z',SH,6.3)
 f('M14 30 24 17 42 10 58 9 75 18 85 34 89 48 81 62 91 76 80 89 66 93 40 90 22 80 14 66 10 47Z',body)
 f('M39 23 57 16 74 23 84 37 68 45 53 38 41 52 26 43Z',hi)
 f('M14 55 26 45 38 59 32 76 20 78Z',sh)
 f('M39 40 49 32 60 37 52 45 64 50 53 53 44 48 31 58 35 47Z',HI)
 f('M45 86 52 78 64 83 67 89 58 92Z',SH)
 # Four strong broad cracked plates in native palette.
 for shape in ('M42 54 51 45 61 50 54 58 58 65 47 68 50 59Z','M65 53 80 48 77 57 81 60 70 69 72 59Z','M39 78 49 69 60 74 52 78 56 87 45 90 47 81Z','M65 79 80 71 86 79 77 82 78 91 69 87Z'):
  f(shape,sh)
 if b=='jungle':
  # Broad real leaf silhouettes, shelf fungi clustered on side.
  for shape in ('M6 25 16 13 32 12 43 24 31 37 22 54 14 43 7 48Z','M24 21 42 9 59 15 56 33 45 44 37 65 29 53 21 58 25 39Z','M13 54 27 47 39 61 33 74 38 87 28 95 18 85 19 72 9 66Z'):
   p(shape,sh,4.3)
  l('M16 32 25 19 M32 48 46 22 M20 65 30 57',hi,3.2)
  for args in [(14,5,21,15),(35,1,25,17),(72,9,20,16),(79,45,17,14),(70,61,24,17)]:
   cap(c,*args,'#a28b66','#e1d1ac','#66563d','shelf')
 elif b=='rice_paddy':
  # Tall dried reed spikes and small paler tiered fungi.
  for shape in ('M5 42 12 17 23 6 25 18 19 39 16 58 7 64 9 47Z','M18 45 26 19 41 7 42 23 34 45 29 75 20 87 21 63Z','M36 22 47 7 56 11 51 31 43 44 40 72 32 83 34 49Z','M67 21 80 10 87 17 80 41 76 64 66 76 69 48 62 38Z'):
   p(shape,sh,4.1);l('M20 32 29 20',hi,2.2)
  for args in [(17,9,16,12),(32,5,21,14),(75,15,16,12),(77,63,18,12)]:
   cap(c,*args,'#a48c60','#d7c6a0','#6d5b3e','shelf')
 elif b=='swamp':
  # Leafy overgrowth and distinctive dark damp fungal bubbles.
  for shape in ('M5 25 18 12 34 13 41 28 26 40 21 58 11 47 5 48Z','M22 22 42 10 58 15 62 28 49 41 42 60 31 51 20 60 25 41Z','M12 52 25 45 37 59 31 79 36 91 24 96 16 84 16 74 7 66Z'):
   p(shape,sh,4.4)
  l('M15 31 26 21 M32 41 47 22 M19 64 29 57',hi,3)
  for args in [(12,5,25,20),(37,1,26,21),(73,8,21,17),(78,45,19,18),(67,65,26,20)]:
   cap(c,*args,'#958b64','#c5c6a0','#625e46','round')
 else:
  # Angular dry lichens and stony shelf growths; no round bubbles.
  for shape in ('M7 27 22 14 37 15 45 29 30 41 21 48 8 42Z','M26 25 42 10 57 16 60 31 46 42 37 56 25 48Z','M12 57 28 49 35 63 33 76 40 88 23 94 14 81Z'):
   p(shape,sh,4.4);f('M17 29 25 20 34 23 30 34 21 36Z',hi)
  for args in [(12,5,25,17),(37,2,27,17),(71,9,20,15),(75,46,22,17),(68,65,23,17)]:
   cap(c,*args,'#a49d83','#ddd0ab','#69614d','shelf')
 if rear and flat:
  # Back: no front fungus pattern, heavy central moss blanket.
  p('M18 21 40 9 62 11 83 22 78 46 66 58 55 48 46 66 34 51 21 62 13 45Z',sh,4.6)
  p('M34 28 44 19 53 31 61 22 72 31 63 43 52 39 49 51 39 42 30 46Z',body,3.6)
 l('M14 33 28 23 M13 41 26 32 M14 49 25 41',SCR,3.1)
def swamper_limb(c,n,b,d):
 p,f,l=c.p,c.f,c.l;sh,body,hi,dark=PAL[b];left=n.endswith('left')
 if n=='pelvis':
  p('M8 15 36 10 56 12 87 5 93 29 77 42 82 62 65 54 61 87 45 72 34 96 23 72 11 88 7 60Z',sh,7.5)
  p('M8 15 36 10 56 12 87 5 93 29 60 39 34 34 8 30Z',body,5)
  l('M25 38 21 65 M45 37 40 76 M64 33 63 58',hi,4)
 elif n.startswith('upper_arm'):
  a='M15 17 39 5 68 4 88 18 95 35 86 50 73 54 80 72 68 91 51 97 26 87 15 70 9 47Z' if left else 'M14 19 39 5 69 8 89 25 94 48 79 64 87 82 71 96 49 98 28 86 12 63 9 42Z'
  p(a,BONE,7.5)
  f('M16 48 31 39 46 51 42 66 29 86 20 67Z',SH)
  f('M58 62 69 54 72 70 60 78Z',SH)
  if b=='jungle':
   p('M12 20 36 6 62 5 85 16 95 34 79 46 69 39 58 53 44 42 28 59 17 44 7 39Z',body,7)
   cap(c,18,4,35,23,'#a28b66','#e1d1ac','#66563d','shelf');cap(c,57,9,29,20,'#a28b66','#e1d1ac','#66563d','shelf')
   p('M13 45 30 37 41 49 36 69 23 81 19 63 9 56Z',sh,4)
  elif b=='rice_paddy':
   p('M12 20 36 6 62 5 85 16 95 34 79 42 68 37 57 48 43 37 25 60 17 45 7 39Z',body,7)
   cap(c,19,4,28,21,'#a48c60','#d7c6a0','#6d5b3e','shelf');cap(c,54,10,25,19,'#a48c60','#d7c6a0','#6d5b3e','shelf')
   p('M21 46 33 38 39 50 31 64 25 79 16 68Z',sh,4)
  elif b=='swamp':
   p('M12 20 36 6 62 5 85 16 95 34 79 46 69 39 58 53 44 42 28 59 17 44 7 39Z',body,7)
   cap(c,13,5,35,26,'#958b64','#c5c6a0','#625e46');cap(c,55,7,35,26,'#958b64','#c5c6a0','#625e46')
   p('M15 43 30 34 40 47 34 68 22 79 18 63 8 55Z',sh,4)
  else:
   p('M12 20 36 6 62 5 85 16 95 34 79 46 69 39 58 53 44 42 28 59 17 44 7 39Z',sh,7)
   cap(c,17,5,36,23,'#a49d83','#ddd0ab','#69614d','shelf');cap(c,58,8,30,18,'#a49d83','#ddd0ab','#69614d','shelf')
   p('M15 42 30 34 41 47 33 65 22 74 15 62Z',hi,4)
  if left:l('M13 31 30 19 M13 40 28 30 M15 48 27 40',SCR,3.5)
 elif n.startswith('forearm'):
  a='M28 5 66 6 89 22 85 42 70 55 80 78 68 96 42 97 19 84 11 60 15 39Z' if left else 'M20 8 58 4 78 20 84 42 75 56 92 78 76 94 46 98 27 86 16 62 17 39Z'
  p(a,BONE,7.5);f('M20 43 35 37 42 60 34 86 22 79 16 60Z',SH);f('M54 59 67 51 72 68 62 80Z',SH)
  if b=='jungle':p('M17 15 39 6 64 7 87 21 82 38 64 32 55 50 41 38 30 55 18 42 10 36Z',body,6.5)
  elif b=='rice_paddy':p('M20 13 38 6 62 8 84 20 72 38 61 31 52 49 39 38 23 57 15 40Z',body,6.5);l('M25 25 36 14 M38 39 50 19',hi,3)
  elif b=='swamp':p('M18 14 40 6 67 8 89 20 84 42 69 36 59 59 47 42 34 61 18 47 9 35Z',sh,6.5);l('M24 25 38 16 M47 42 57 24',hi,3)
  else:p('M17 15 39 6 64 7 87 21 82 38 65 31 55 48 41 38 30 53 18 42 10 36Z',sh,6.5);p('M24 20 39 11 52 20 45 33 27 38Z',hi,4)
  for shape in ('M41 58 48 52 54 62 49 72Z','M62 75 68 70 71 79 65 87Z'):f(shape,SH)
 elif n.startswith('hand'):
  # Massive original swamp hand: distinct thick individual fingers, not
  # elongated human glove.
  a='M22 9 55 5 77 15 91 31 97 53 92 68 80 74 72 63 69 85 56 96 43 95 36 80 31 94 18 87 13 70 5 63 6 42Z' if left else 'M27 7 58 5 83 21 94 40 95 61 86 74 76 70 69 88 55 98 41 92 35 80 27 92 14 83 10 67 3 52 9 31Z'
  p(a,BONE,8);f('M25 16 40 13 35 39 26 65 17 72 11 52 17 33Z',SH)
  l('M33 65 37 87 M57 61 55 91 M76 48 76 72' if left else 'M29 64 25 84 M49 64 43 88 M73 55 67 84',INK,6.6)
  f('M40 27 53 21 50 31 42 35Z',SH);f('M64 37 73 31 72 40 65 43Z',SH)
 elif n.startswith('thigh'):
  a='M10 20 38 6 69 6 90 17 95 44 89 66 81 91 61 98 30 93 17 77 12 53Z' if left else 'M14 15 42 6 71 10 92 27 91 48 82 73 84 88 57 98 33 92 20 76 9 48Z'
  p(a,body,7.7);f('M17 27 31 17 43 26 37 46 28 64 32 85 23 79 17 63Z',sh)
  f('M51 37 62 24 73 35 67 50 57 58Z',sh);f('M56 72 72 59 77 72 70 86 57 91Z',sh)
  p('M9 20 38 6 69 6 90 17 95 34 83 45 73 35 60 49 47 34 29 48 17 37Z',sh,6.8)
  if b=='jungle':p('M15 20 31 10 42 23 34 41 24 35Z',hi,3.4)
  elif b=='rice_paddy':l('M19 26 34 15 M35 30 49 14 M57 31 70 16',hi,3.4)
  elif b=='swamp':p('M18 22 32 10 46 24 39 39 29 44Z',body,3.8)
  else:p('M23 19 37 12 48 24 37 36 25 32Z',hi,3.4)
 elif n.startswith('shin'):
  a='M18 15 68 6 85 24 77 49 82 79 61 97 30 91 14 74Z' if left else 'M24 6 77 18 87 41 78 63 81 84 54 96 26 86 13 64Z'
  p(a,BONE,8);p('M18 15 68 6 85 24 77 49 64 41 51 61 36 48 22 58 13 37Z' if left else 'M24 6 77 18 87 41 72 59 57 48 45 60 29 50 15 39Z',body,7.3)
  f('M28 65 35 56 42 66 35 78Z',SH)
  if b=='rocks':p('M48 70 59 62 66 74 56 84Z',hi,3.5)
 elif n.startswith('foot'):
  # Bare heavy flat three-toed foot, original shared facing.
  p('M17 10 36 5 52 10 68 5 85 18 86 36 94 49 98 83 73 95 25 95 3 82 9 48Z',body,7.3)
  p('M10 48 28 37 71 37 90 48 96 82 72 93 27 93 5 81Z',BONE,7.1)
  f('M12 49 29 42 48 43 42 70 20 83 9 78Z',SH);f('M51 43 70 42 85 52 84 76 69 81 51 74Z',HI)
  l('M38 74 37 92 M66 72 66 92',INK,6.7)
 else:raise KeyError(n)
def draw(kind,name,size,b,d=1):
 mirror=name in ('head','torso') and d in (3,4,7)
 if mirror:d={3:1,4:0,7:5}[d]
 c=Vector()
 if kind=='spitter':
  if name=='head':spitter_head(c,b,d)
  elif name=='torso':spitter_torso(c,b,d)
  else:spitter_limb(c,name,b,d)
  # Spitter's original left/right foot regions face opposite ways.
  if name=='foot_right':mirror=True
 elif kind=='swamper':
  if name=='head':swamper_head(c,b,d)
  elif name=='torso':swamper_torso(c,b,d)
  else:swamper_limb(c,name,b,d)
 else:raise KeyError(kind)
 return c.out(size,mirror)
def generate(kind):
 data=DATA[kind];source=Image.open(ROOT/data['atlas'].removeprefix('res://'));outdir=SKINS/'variants'
 for b in BIOMES:
  atlas=Image.new('RGBA',source.size);regions={}
  for d,parts in data['directions'].items():
   for name,info in parts.items():
    r=tuple(info['independent_rect'])
    if r not in regions:regions[r]=(kind,name,(r[2],r[3]),b,int(d))
  with ThreadPoolExecutor(max_workers=4) as pool:
   for r,im in zip(regions,pool.map(lambda args:draw(*args),regions.values())):
    assert im.getbbox();atlas.paste(im,(r[0],r[1]))
  atlas.save(outdir/f'{kind}_{b}.webp',lossless=True,quality=95,method=5,exact=True)
  print(kind,b,len(regions),flush=True)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('kind',nargs='*',default=['spitter','swamper']);a=p.parse_args()
 for k in a.kind:generate(k)
