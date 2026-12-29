"""Independent native vector controls for the three remaining types.
Full native eight-direction candidate, original pose and dimensions, no gameplay changes."""
from pathlib import Path
import json,argparse
from PIL import Image,ImageOps
R=Path(__file__).resolve().parents[1]
SKINS=R/'assets/characters/skeletons'
DATA=json.loads((SKINS/'index.json').read_text())['skins']
import tempfile,subprocess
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

ORDER=['torso','pelvis','head','upper_arm_left','forearm_left','hand_left','upper_arm_right','forearm_right','hand_right','thigh_left','shin_left','foot_left','thigh_right','shin_right','foot_right']
def head_cube(c,skin,shade,light,lower=False):
 p,f,l=c.p,c.f,c.l
 p('M7 22 56 6 94 22 94 80 51 96 7 78Z',skin,6.8)
 p('M7 22 56 6 94 22 51 42Z',light,5.5)
 p('M7 22 51 42 51 96 7 78Z',shade,5.5)
 f('M15 28 45 45 45 84 15 73Z',shade)
 l('M15 41 29 32 M15 50 30 39 M16 60 29 49',SCR,3.8)
 y=62 if lower else 56
 p(f'M58 {y} 69 {y-4} 69 {y+10} 58 {y+14}Z',INK,0)
 p(f'M78 {y-8} 89 {y-12} 89 {y+2} 78 {y+6}Z',INK,0)
def draw_diagonal(kind,n,size,b):
 c=Vector();p,f,l=c.p,c.f,c.l
 sh,body,hi,dark=PAL[b];left=n.endswith('left')
 if kind=='bomber':
  if n=='head':
   head_cube(c,BONE,SH,HI,True)
   if b=='jungle':
    p('M7 23 25 12 56 6 94 22 94 41 82 35 73 47 62 39 52 51 40 39 30 48 20 40 7 45Z',dark,5.3)
    f('M12 23 56 11 89 22 52 36 27 30Z',body)
    p('M8 26 3 12 18 5 31 16 24 31Z',sh,3.6);l('M10 15 24 24',hi,2.7)
   else:
    p('M7 25 51 43 94 24 94 40 51 58 7 41Z',hi,4.7);f('M12 27 51 46 89 28 89 36 51 53 12 38Z','#dac9a3')
    p('M7 27 2 37 8 50 19 43 23 34Z',body,3.8)
  elif n=='torso':
   # Invented organic/medical bottle shapes remain a visual identity only,
   # entirely fictional closed canisters, no device function specified.
   p('M10 24 26 12 52 14 67 6 87 18 93 39 92 85 72 97 42 94 18 86 7 61Z',body,6.5)
   # Rear visible side silhouette and chunky purple mutation vessel.
   if b=='jungle':
    p('M8 18 25 4 46 6 56 18 54 74 40 89 18 85 7 72Z','#3c392b',5.7)
    p('M12 20 25 9 44 11 50 21 43 32 23 34 12 27Z','#bca884',4)
    p('M16 33 46 29 47 63 39 77 18 73Z','#8a548f',4.4)
    f('M20 35 30 36 31 62 21 68Z','#bc8ab5')
    p('M10 52 48 48 49 59 12 63Z',sh,4.5)
    p('M52 16 67 9 86 21 92 39 81 48 67 33 60 54 48 48Z',hi,5)
    p('M61 38 72 31 81 44 79 87 65 93Z',dark,4.5)
    p('M35 55 48 48 56 61 48 77 36 72Z',sh,4.4)
   else:
    p('M8 17 24 5 46 8 57 21 53 53 47 79 30 91 13 83 7 70Z','#4a4134',5.7)
    p('M10 21 24 10 43 12 52 21 45 30 24 32Z',hi,4)
    p('M14 32 27 35 29 69 16 72Z','#865780',4.1)
    p('M32 34 48 30 47 66 40 78 32 73Z','#a875a4',4.1)
    p('M11 53 48 48 47 60 13 63Z',body,4.3)
    p('M52 15 68 8 86 19 92 40 78 49 66 32 59 56 47 47Z',hi,5)
    p('M60 39 71 33 81 44 79 84 65 94Z',dark,4.5)
    p('M62 65 82 59 83 77 64 84Z',hi,4.2)
   l('M55 29 65 21 M55 38 66 30 M58 45 69 38',SCR,3.4)
  elif n=='pelvis':
   p('M7 15 32 9 57 12 88 8 93 40 75 55 61 45 48 82 34 62 22 90 8 65Z',dark,7.5);p('M8 15 88 8 92 27 55 38 10 32Z',body,5)
  elif n.startswith('upper_arm'):
   a='M28 10 58 4 81 14 92 33 78 52 63 59 71 86 54 97 29 90 18 64 8 46 18 24Z' if left else 'M18 7 47 4 75 17 85 38 76 54 90 79 74 96 48 98 34 85 39 60 17 50 8 30Z'
   p(a,BONE,8.4);p('M28 10 58 4 81 14 92 33 79 52 65 44 54 60 41 47 27 55 8 46 18 24Z' if left else 'M18 7 47 4 75 17 85 38 76 54 63 45 47 59 34 48 17 50 8 30Z',body,8)
   f('M30 15 58 9 77 18 83 30 64 27 42 31 20 43Z' if left else 'M21 13 46 9 69 20 75 33 51 28 27 42Z',hi)
   if left:l('M18 28 40 15 M17 38 40 25 M20 46 35 36',SCR,3.4)
  elif n.startswith('forearm'):
   a='M28 5 82 18 67 48 90 71 80 92 59 98 41 87 31 96 15 77 7 55Z' if left else 'M13 18 67 5 77 40 92 63 84 91 61 98 51 86 40 96 14 80 22 54Z'
   p(a,BONE,8.2);f('M31 13 60 20 48 46 59 79 42 88 27 75 17 54Z',SH)
   if b=='jungle':p('M21 51 32 43 42 55 33 68 22 65Z','#875987',3);p('M54 68 64 62 69 74 59 82Z','#9b6b9b',2.8)
   else:p('M23 52 65 47 74 61 29 70Z',hi,4.5);l('M30 56 66 52 M35 64 70 60',sh,3)
  elif n.startswith('hand'):
   a='M25 11 66 5 88 22 96 58 80 77 75 65 71 90 52 96 34 93 30 80 24 89 12 76 6 52Z' if left else 'M26 6 76 13 89 32 95 60 83 85 64 94 45 94 35 88 24 76 15 81 5 55 10 29Z'
   p(a,BONE,8.3);f('M24 18 40 15 33 59 18 74 12 51Z' if left else 'M27 13 42 15 34 56 20 74 12 55 16 32Z',SH);l('M33 70 38 89 M55 71 58 91 M75 50 82 76' if left else 'M28 65 23 79 M50 73 46 91 M72 66 67 89',INK,7)
  elif n.startswith('thigh') or n.startswith('shin'):
   a='M14 18 75 7 90 30 81 57 78 87 60 97 29 91 12 75Z' if left else 'M22 6 80 22 87 50 78 88 39 97 20 80 11 40Z'
   p(a,BONE,8);p('M14 18 75 7 90 30 81 53 67 45 53 62 40 53 24 65 12 45Z' if left else 'M22 6 80 22 87 50 71 58 59 48 43 62 28 52 11 40Z',body,7.7)
   if b=='rocks':p('M23 60 69 50 77 74 62 88 28 86Z',hi,4.5);l('M29 65 70 57 M31 75 69 68',sh,3)
   elif n.startswith('shin'):p('M37 67 45 59 56 65 53 79 42 82Z','#91658a',3)
  elif n.startswith('foot'):
   p('M10 8 57 4 57 39 94 50 97 75 66 95 8 80 5 51Z',dark,7.6);p('M13 11 53 8 53 39 91 50 64 70 8 53Z',body,6);p('M56 45 73 40 90 50 65 60Z',hi,3);l('M13 61 32 47 M13 71 32 57 M13 80 29 67' if left else 'M76 70 89 61 M76 80 89 70',SCR,4.4)
 elif kind=='tank':
  skin='#a89689';shade='#705f59';light='#c6b3a2';plate='#4e5143' if b=='jungle' else '#777163'
  if n=='head':
   head_cube(c,BONE,SH,HI,True)
   if b=='jungle':
    p('M6 22 26 10 57 5 91 19 95 34 77 34 64 45 48 38 30 47 8 37Z',plate,5.6)
    p('M8 40 28 46 33 68 24 85 7 78Z',dark,4.5)
    l('M13 26 29 16 M12 35 31 24 M14 43 30 33',SCR,3.6)
   else:
    p('M7 25 51 40 94 23 94 36 51 53 7 38Z',hi,4.5);p('M7 40 29 46 32 69 23 84 7 78Z',dark,4.6)
   p('M11 72 51 91 94 75 94 85 51 97 9 82Z',dark,5)
  elif n=='torso':
   p('M6 31 15 13 37 5 60 7 81 6 96 24 96 78 83 92 55 97 21 88 5 66Z',dark,6.4)
   if b=='jungle':
    # overlapping rectangular armor flaps and leaf-matted shoulder guard.
    p('M7 23 18 10 37 6 55 17 49 43 33 50 10 40Z',plate,5.9)
    p('M7 22 18 10 37 6 55 17 36 27Z',hi,4.6)
    p('M21 41 49 32 60 50 55 81 30 86 11 72Z',plate,5)
    f('M18 45 39 40 47 50 43 64 23 72 16 67Z',body)
    p('M30 73 48 67 49 78 30 84Z',dark,3.8)
    p('M54 31 79 21 91 35 89 60 75 69 57 71Z',body,5.5)
    p('M57 39 83 29 89 40 85 56 60 65Z',plate,4.7)
    for dx in (62,72,82):p(f'M{dx} 42 {dx+4} 40 {dx+4} 56 {dx} 58Z',dark,2)
    p('M52 34 61 31 61 43 52 46Z',hi,3.8)
    p('M59 69 94 58 92 81 80 92 59 97Z',plate,5.7)
    p('M60 76 90 66 90 79 80 90 60 94Z',dark,4.5)
    p('M63 80 72 77 72 88 63 91Z',hi,3);p('M79 74 88 70 87 81 79 85Z',hi,3)
    p('M64 34 80 28 80 40 65 45Z',hi,3)
    p('M14 18 16 7 29 5 35 15 28 27Z',sh,3.8)
    l('M17 51 33 44 M17 61 33 53 M17 69 31 62',SCR,3.7)
   else:
    p('M7 24 19 9 37 6 56 17 49 42 33 53 8 43Z',plate,5.9);p('M7 24 19 9 37 6 56 17 35 27Z',hi,4.5)
    p('M18 44 47 34 59 52 56 82 28 89 8 74Z',plate,5.5)
    f('M16 49 35 40 47 49 42 65 21 76 14 67Z',body)
    p('M27 75 48 68 48 81 30 86Z',dark,3.8)
    p('M59 29 80 15 93 30 96 53 87 68 64 75 57 52Z',body,5.6)
    p('M54 30 66 25 66 37 54 41Z',hi,3.8)
    p('M61 60 87 52 91 62 81 71 63 74Z',plate,4.5)
    p('M63 70 88 61 93 80 79 92 59 97Z',plate,5.6)
    p('M60 78 90 67 89 79 77 90 61 94Z',dark,4.5)
    p('M64 82 73 79 73 89 64 92Z',hi,3);p('M79 76 87 72 86 82 78 85Z',hi,3)
    p('M65 39 81 34 88 47 80 57 66 61 61 50Z',hi,3.5)
    l('M70 46 80 42 77 52',sh,3.6)
    p('M16 48 29 41 38 54 30 67 16 63Z',hi,3.5)
    l('M17 51 30 47 M16 60 31 55',SCR,3.3)
  elif n=='pelvis':
   p('M7 18 32 7 56 12 79 5 94 19 95 61 80 89 59 80 50 92 40 79 20 91 6 66Z',dark,7.4)
   p('M7 18 32 7 56 12 79 5 94 19 88 36 54 44 13 35Z',plate,5);p('M39 22 60 22 59 37 40 39Z',hi,3.8)
  elif n.startswith('upper_arm'):
   a='M9 20 33 6 67 6 91 20 95 43 80 59 76 80 61 96 36 94 17 79 13 54Z' if left else 'M12 19 36 6 69 8 91 25 95 47 78 63 83 81 67 95 43 98 23 82 9 50Z'
   p(a,skin,7.8);f('M18 56 34 46 44 63 33 84 20 76Z',shade)
   p('M9 20 33 6 67 6 91 20 95 43 73 57 55 45 37 56 12 43Z',plate,7.3)
   p('M9 20 33 6 67 6 91 20 64 33 34 26Z',hi,5.3)
   if b=='jungle':p('M19 30 32 22 42 38 33 48 20 44Z',sh,4.2)
   else:p('M21 30 45 27 50 43 27 48Z',body,4.5)
   p('M40 62 51 54 59 66 53 80 44 77Z','#906181',3.3);l('M62 58 67 69 60 78','#97678c',4)
  elif n.startswith('forearm'):
   a='M15 16 43 6 77 9 92 26 88 49 79 59 84 84 63 96 31 92 12 78 10 48Z'
   p(a,plate,7.8);p('M15 16 43 6 77 9 92 26 90 45 60 56 19 43Z',hi,5.5)
   p('M11 48 54 62 85 48 84 67 55 78 15 66Z',dark,5.2)
   l('M17 69 35 59 M17 79 36 69 M22 87 36 78',SCR,4.2)
  elif n.startswith('hand'):
   a='M15 17 39 6 63 5 86 19 96 39 96 61 78 75 72 91 54 98 39 90 26 95 12 83 4 59 5 39Z'
   p(a,skin,8.8);f('M16 23 37 13 43 24 31 45 24 76 13 69 10 46Z',shade)
   l('M32 69 27 88 M52 67 51 92 M77 52 77 75',INK,7)
   l('M37 22 49 32 42 43 52 55 M66 18 74 28 69 42','#855579',4.2)
  elif n.startswith('thigh') or n.startswith('shin'):
   a='M11 18 36 6 73 7 88 27 88 50 81 87 60 96 25 91 10 73Z'
   p(a,dark,8);f('M16 22 37 12 46 24 39 63 22 82 16 70Z',plate)
   p('M14 51 40 45 78 41 87 58 83 80 62 90 25 86 14 71Z',plate,6.5)
   p('M15 51 40 45 78 41 87 53 57 63 20 61Z',hi,4.6);l('M19 72 33 65 M20 79 33 72',SCR,3.6)
  elif n.startswith('foot'):
   p('M10 8 57 4 57 39 94 50 97 75 66 95 8 80 5 51Z',dark,7.8);p('M13 11 53 8 53 39 91 50 64 70 8 53Z',plate,6);p('M56 45 73 40 90 50 65 60Z',hi,3);l('M13 61 32 47 M13 71 32 57 M13 80 29 67' if left else 'M76 70 89 61 M76 80 89 70',SCR,4.4)
 elif kind=='devil':
  skin='#9c443a';shade='#612e28';light='#c36c50';horn='#c8aa79';plate='#9a7845'
  if n=='head':
   # Low square horned face; two different organic horn silhouettes.
   p('M9 40 52 26 90 41 94 77 53 97 9 79Z',skin,6.8)
   p('M9 40 52 26 90 41 53 57Z',light,5.4)
   p('M9 40 53 57 53 97 9 79Z',shade,5.3)
   if b=='jungle':
    p('M13 54 6 33 10 18 27 6 39 3 26 19 23 32 34 41 31 54Z',skin,5.8)
    f('M11 32 16 18 33 7 23 21 19 34 27 42 23 49Z',horn)
    p('M78 42 85 27 77 15 68 4 84 8 95 23 90 41Z',skin,5.8)
    p('M11 33 4 21 14 17 20 25 17 38Z',sh,3.8)
    p('M25 29 32 17 39 22 36 34 31 43Z',body,3.7)
    f('M83 11 92 24 88 35 84 28 78 18Z',horn)
    p('M13 44 30 37 37 45 30 57 16 58Z',body,3.7)
   else:
    p('M11 51 7 32 12 20 24 12 25 2 37 12 33 23 25 32 26 39 36 47 28 54Z',skin,5.8)
    f('M12 32 17 19 29 10 24 23 19 35 27 45 22 48Z',horn)
    p('M78 43 84 31 76 23 78 19 88 17 96 26 91 38 84 44Z',skin,5.8)
    f('M80 21 91 27 88 34 84 29Z',horn);l('M78 19 86 18',HI,3.4)
    l('M44 34 51 39 46 43 55 48',shade,3.7)
   p('M60 63 72 58 72 72 60 77Z','#e7b44f',3);p('M80 55 91 51 91 65 80 70Z','#e7b44f',3)
   l('M15 61 29 51 M15 70 29 60 M17 78 30 69',SCR,3.4)
  elif n=='torso':
   p('M9 28 24 10 45 7 59 6 80 13 92 29 96 53 88 82 65 96 43 95 16 83 5 58Z',skin,6.4)
   f('M16 30 30 16 45 12 59 13 77 20 87 32 69 43 53 39 38 46 20 41Z',light)
   p('M8 29 4 17 16 13 17 3 28 12 38 10 50 28 37 43 22 44Z',plate,5.2)
   p('M65 15 73 4 80 15 88 10 90 22 96 29 82 43 68 40Z',plate,5.2)
   if b=='jungle':
    p('M14 33 27 17 38 24 35 35 23 43Z',body,3.7)
    p('M12 30 9 15 22 12 29 3 35 18 29 32 20 44Z',body,4.2)
    p('M67 18 75 5 84 16 93 23 83 35 71 39Z',sh,4.1)
    l('M16 28 24 16 M76 21 84 18',HI,3)
    p('M11 49 21 40 29 52 24 68 32 82 22 88 14 75Z',sh,4)
   else:
    p('M8 28 8 17 21 8 35 14 44 24 34 42 17 40Z',hi,4.9)
    p('M65 19 73 9 87 15 94 29 83 42 67 38Z',hi,4.6)
    l('M21 15 23 24 18 29 27 34 M75 16 78 24 74 28',SH,3.1)
    p('M62 48 81 42 85 57 70 67Z',plate,4.2)
   p('M22 44 42 40 49 52 43 66 25 62Z',skin,4.3);p('M54 47 75 39 86 49 76 63 57 65Z',skin,4.3)
   f('M25 47 40 44 45 52 34 56Z',light);f('M58 49 75 43 81 49 66 55Z',light)
   l('M47 48 52 93 M26 70 40 75 M62 76 80 68 M28 85 42 87 M62 86 79 78',shade,5)
  elif n=='pelvis':
   p('M7 18 35 8 60 13 89 6 95 31 83 55 69 48 54 82 38 63 24 89 10 61Z',dark,7.8);p('M7 18 35 8 60 13 89 6 95 31 54 43 13 35Z',plate,5.2)
  elif n.startswith('upper_arm'):
   a='M22 11 53 5 82 15 92 32 80 52 65 63 70 84 54 96 30 91 17 73 9 43Z';p(a,skin,8)
   p('M13 20 8 9 22 13 28 2 41 13 56 5 69 12 87 24 93 35 73 50 50 43 34 58 12 42Z',plate,6.6)
   f('M16 22 28 15 44 19 57 12 70 18 84 28 70 39 50 34 34 46Z',horn)
   if b=='jungle':p('M14 29 27 17 38 23 30 39 17 43Z',body,3.8)
   else:p('M18 26 31 17 43 26 35 40 20 41Z',hi,3.8)
   l('M22 58 39 47 M21 68 39 57 M25 78 39 68',SCR,3.6)
  elif n.startswith('forearm'):
   a='M28 6 77 15 69 49 91 78 77 94 50 98 31 87 19 95 10 76 7 55Z';p(a,skin,8.3);f('M32 14 58 20 49 50 60 79 41 89 23 73 16 54Z',shade)
   if b=='jungle':p('M24 54 41 45 52 56 42 72 28 73Z',body,3.8)
   else:p('M22 51 48 44 59 59 43 74 27 68Z',plate,4)
   l('M17 45 31 35 M17 55 31 45 M19 64 31 55',SCR,3.4)
  elif n.startswith('hand'):
   a='M20 11 57 6 79 16 94 39 96 55 81 73 72 62 68 90 52 98 39 89 29 94 18 79 11 73 5 47Z';p(a,skin,8.1);f('M23 18 40 14 33 60 17 74 11 51Z',shade);l('M31 66 28 89 M52 66 52 94 M77 49 76 75',INK,7)
  elif n.startswith('thigh') or n.startswith('shin'):
   a='M16 18 72 6 88 29 76 84 59 97 28 91 12 77Z' if left else 'M24 6 79 23 88 64 75 89 39 97 18 79 11 42Z';p(a,skin,7.8);f('M22 25 39 17 49 29 40 53 28 69 24 82 19 70Z',shade)
   l('M22 57 37 47 M22 67 37 57 M24 76 36 67',SCR,3.6)
  elif n.startswith('foot'):
   p('M10 8 57 4 57 39 94 50 97 75 66 95 8 80 5 51Z',dark,7.8);p('M13 11 53 8 53 39 91 50 64 70 8 53Z',plate,6);p('M56 45 73 40 90 50 65 60Z',hi,3);l('M13 61 32 47 M13 71 32 57 M13 80 29 67' if left else 'M76 70 89 61 M76 80 89 70',SCR,4.4)
 else:raise KeyError(kind)
 if b in ('rice_paddy','swamp'):
  # New materials and silhouettes, not a tint. Details are always within
  # the specific native art component, so rig and injury masks stay valid.
  if n=='head':
   if kind=='bomber':
    if b=='rice_paddy':
     p('M7 25 29 32 51 39 94 22 96 33 51 51 7 37Z',body,4.7);l('M14 30 39 41 M50 42 88 28',hi,3.2)
     p('M8 32 3 45 12 55 18 42 24 48 22 36Z',sh,3.5)
    else:
     p('M7 23 25 12 56 6 94 22 94 38 81 33 72 43 63 36 52 50 39 35 28 45 20 33 7 44Z',sh,5.3)
     f('M12 23 56 11 89 22 52 36 27 30Z',body)
     p('M10 28 17 20 28 25 22 40 14 48 8 41Z',hi,3.5)
   elif kind=='tank':
    if b=='rice_paddy':
     p('M8 20 25 9 57 5 92 20 90 33 52 45 9 32Z',body,5.3)
     p('M8 20 25 9 57 5 92 20 52 31Z',hi,4.6)
     l('M15 27 35 34 52 39 84 25',sh,3.5)
    else:
     p('M8 21 24 10 51 7 58 16 48 28 32 32 22 47 7 39Z',sh,4.5)
     p('M10 25 23 17 34 18 30 29 21 36 12 37Z',body,3.5)
   else:
    # Devil's wet/field growths cover crown margins, not eyes.
    if b=='rice_paddy':
     p('M9 34 27 21 39 34 30 45 18 45Z',plate,4.1)
     p('M71 30 78 21 91 30 89 40 77 44Z',horn,3.8)
     l('M39 37 52 43 70 36',shade,4)
    else:
     p('M9 35 22 21 31 25 36 38 22 52 11 47Z',sh,4)
     p('M70 34 81 23 91 32 89 40 76 48Z',body,4)
     l('M20 31 29 27 M76 36 83 29',hi,3)
  elif n=='torso':
   if kind=='bomber':
    if b=='rice_paddy':
     p('M9 42 24 33 34 45 29 61 39 78 25 87 15 74 9 61Z',body,4.9)
     l('M16 48 28 44 M16 57 29 52 M19 66 31 61',hi,3.3)
     p('M60 52 82 44 87 60 72 71 60 66Z',hi,4.5)
    else:
     p('M14 35 29 27 39 43 34 60 40 79 27 88 17 77 8 63Z',sh,4.6)
     p('M58 62 81 54 88 67 75 82 60 78Z',body,4.2);l('M64 65 80 59',hi,3)
   elif kind=='tank':
    if b=='rice_paddy':
     p('M12 31 32 21 45 27 48 42 29 52 12 45Z',body,4.7)
     l('M17 33 35 26 M17 41 35 34 M20 47 34 41',hi,3)
     p('M63 40 82 34 90 47 79 59 64 63Z',hi,4.5)
     l('M67 47 84 43 M68 54 81 51',sh,3)
    else:
     p('M13 29 29 19 43 27 37 45 21 53 13 44Z',sh,4.8)
     p('M56 49 69 37 88 39 88 56 76 66 60 64Z',body,4.5)
     p('M64 43 73 38 80 44 76 52 67 55Z',hi,3.5)
   else:
    if b=='rice_paddy':
     p('M10 29 26 15 42 24 32 39 17 41Z',hi,4.5)
     p('M65 19 75 9 89 18 94 29 82 42 68 39Z',body,4.6)
     l('M18 29 31 21 M74 27 86 22',SCR,3)
    else:
     p('M9 29 24 13 41 22 35 39 19 45Z',sh,4.6)
     p('M66 21 75 10 88 18 95 30 80 44 67 40Z',body,4.6)
     p('M24 50 34 43 40 54 33 65 24 62Z',sh,3.2)
  elif n.startswith('forearm'):
   if b=='swamp':p('M18 53 43 41 56 53 45 70 27 74Z',sh,4.2)
   else:p('M20 49 65 42 75 62 29 71Z',body,4.5);l('M26 54 65 47 M30 63 68 55',hi,3)
 return c.out(size)

def directional_head(kind,c,b,d):
 p,f,l=c.p,c.f,c.l;sh,body,hi,dark=PAL[b];rear=d>=5;flat=d in (2,6)
 if kind=='devil':
  skin='#9c443a';shade='#612e28';light='#c36c50';horn='#c8aa79'
  if flat:
   p('M14 35 36 24 64 24 86 35 89 83 65 96 35 96 11 83Z',shade if rear else skin,6.8)
   p('M14 35 36 24 64 24 86 35 64 47 36 47Z',light,5.6)
   if not rear:
    p('M25 61 40 61 40 76 25 76Z','#e7b44f',3);p('M60 61 75 61 75 76 60 76Z','#e7b44f',3)
   p('M12 54 5 35 9 20 23 7 35 3 24 20 21 34 35 44 29 57Z',skin,5.9)
   f('M11 33 15 21 28 10 21 22 17 34 27 43 22 49Z',horn)
   if b=='rocks':
    p('M74 44 81 31 74 21 80 16 89 16 96 30 91 43 84 55Z',skin,5.8)
    f('M81 22 91 30 87 40 83 32Z',horn)
   else:
    p('M70 43 79 31 76 20 65 3 78 7 92 20 96 35 89 54Z',skin,5.9)
    f('M78 11 90 22 91 33 85 43 80 32Z',horn)
  else:
   seam=61 if d==0 else 44
   p(f'M9 40 52 26 90 41 94 77 53 97 9 79Z',shade if rear else skin,6.8)
   p(f'M9 40 52 26 90 41 {seam} 57Z',light,5.5)
   p(f'M9 40 {seam} 57 {seam} 96 9 79Z',shade,5.3)
   if not rear:
    p('M78 55 91 51 91 65 78 70Z','#e7b44f',3)
   p('M13 54 6 33 10 18 27 6 39 3 26 19 23 32 34 41 31 54Z',skin,5.8)
   f('M11 32 16 18 33 7 23 21 19 34 27 42 23 49Z',horn)
   if d==5:
    p('M70 39 77 26 72 15 65 6 81 9 92 22 87 37Z',skin,5.3)
    f('M81 12 89 23 85 31 80 24Z',horn)
  if b=='jungle':
   p('M11 33 4 21 14 17 20 25 17 38Z',sh,3.8)
   p('M25 29 32 17 39 22 36 34 31 43Z',body,3.7)
  elif b=='rice_paddy':
   p('M12 38 26 28 36 38 29 48 16 49Z',body,4)
   l('M17 39 28 32',hi,3)
  elif b=='swamp':
   p('M9 35 22 21 31 25 36 38 22 52 11 47Z',sh,4)
   p('M17 43 26 34 32 40 22 48Z',body,3)
  else:l('M45 37 51 42 46 47 55 51',shade,3.7)
  if not flat:l('M15 61 29 51 M15 70 29 60 M17 78 30 69',SCR,3.4)
  else:l('M17 60 22 54 M17 68 23 61 M18 76 23 70',SCR,3)
  return
 # Native cubic head scales different from body; no eyes on rear. Both
 # species have familiar hair/helmet outline but distinctive material.
 skin=SH if rear else BONE
 if flat:
  p('M11 20 30 5 70 5 89 20 90 80 74 94 26 94 10 80Z',skin,6.8)
  p('M11 20 30 5 70 5 89 20 70 31 30 31Z',HI,5.5)
  f('M17 29 28 36 29 83 16 77Z',SH)
  if not rear:
   p('M26 61 40 61 40 75 26 75Z',INK,0);p('M60 61 74 61 74 75 60 75Z',INK,0)
 else:
  seam=62 if d==0 else 45
  p(f'M7 22 56 6 94 22 94 80 51 96 7 78Z',skin,6.8)
  p(f'M7 22 56 6 94 22 {seam} 42Z',HI,5.5)
  p(f'M7 22 {seam} 42 {seam} 96 7 78Z',SH,5.5)
  if not rear:p('M78 59 89 55 89 69 78 73Z',INK,0)
  l('M15 41 29 32 M15 50 30 39 M16 60 29 49',SCR,3.8)
 if b=='rocks':
  if flat:p('M10 25 30 32 70 32 90 25 90 40 70 45 30 45 10 40Z',hi,4.5)
  else:p('M7 25 51 43 94 24 94 40 51 58 7 41Z',hi,4.7);p('M7 27 2 37 8 50 19 43 23 34Z',body,3.8)
 elif b=='rice_paddy':
  if flat:p('M10 20 30 5 70 5 90 20 90 37 70 43 30 43 10 37Z',body,5.3);f('M15 20 31 10 69 10 85 20 70 28 30 28Z',hi)
  else:p('M7 23 25 12 56 6 94 22 94 35 78 32 51 48 7 39Z',body,5.3);f('M12 23 56 11 89 22 52 36 27 30Z',hi)
  l('M15 26 29 32',hi,3)
 elif b=='swamp':
  p('M7 23 25 12 56 6 70 12 66 24 48 31 37 41 29 34 22 45 7 39Z',sh,5.3)
  p('M10 28 17 20 28 25 22 40 14 48 8 41Z',body,3.5)
 else:
  p('M7 23 25 12 56 6 94 22 94 35 82 31 73 41 62 34 51 45 40 36 30 45 20 35 7 39Z',dark,5.3)
  f('M12 23 56 11 89 22 52 36 27 30Z',body)
  if kind=='bomber':p('M8 26 3 12 18 5 31 16 24 31Z',sh,3.6);l('M10 15 24 24',hi,2.7)
 if kind=='tank':
  p('M10 76 28 86 50 90 74 85 94 76 94 86 51 97 10 86Z',dark,5)
  if not flat:p('M8 42 29 46 32 69 23 84 7 78Z',dark,4.6)
def vessel(c,x,y,w,h,b):
 """Decorative imaginary canister; not a functional device schematic."""
 p,f,l=c.p,c.f,c.l;sh,body,hi,dark=PAL[b]
 # Hand painted silhouette and fantasy purple window; fully enclosed.
 p(f'M{x} {y+h*.15} {x+w*.21} {y} {x+w*.76} {y} {x+w} {y+h*.15} {x+w*.95} {y+h*.86} {x+w*.7} {y+h} {x+w*.23} {y+h*.96} {x} {y+h*.8}Z',dark,5.2)
 p(f'M{x+w*.08} {y+h*.16} {x+w*.27} {y+h*.06} {x+w*.74} {y+h*.06} {x+w*.92} {y+h*.15} {x+w*.74} {y+h*.27} {x+w*.28} {y+h*.27}Z',hi,4)
 if b in ('swamp','jungle'):
  p(f'M{x+w*.14} {y+h*.32} {x+w*.84} {y+h*.29} {x+w*.83} {y+h*.78} {x+w*.62} {y+h*.88} {x+w*.16} {y+h*.81}Z','#925b91',4.1)
  f(f'M{x+w*.2} {y+h*.35} {x+w*.38} {y+h*.35} {x+w*.37} {y+h*.75} {x+w*.22} {y+h*.78}Z','#bd8cb7')
 else:
  p(f'M{x+w*.12} {y+h*.3} {x+w*.42} {y+h*.33} {x+w*.42} {y+h*.8} {x+w*.14} {y+h*.77}Z','#925b91',3.8)
  p(f'M{x+w*.54} {y+h*.33} {x+w*.86} {y+h*.28} {x+w*.84} {y+h*.75} {x+w*.61} {y+h*.85}Z','#a875a4',3.8)
 p(f'M{x+w*.04} {y+h*.55} {x+w*.95} {y+h*.51} {x+w*.95} {y+h*.65} {x+w*.06} {y+h*.7}Z',body,4.5)
def directional_torso(kind,c,b,d):
 p,f,l=c.p,c.f,c.l;sh,body,hi,dark=PAL[b];rear=d>=5;flat=d in (2,6)
 if kind=='bomber':
  if flat:
   p('M7 25 24 11 42 15 64 10 85 19 93 36 94 83 79 94 51 98 18 87 6 60Z',body,6.5)
   if rear:
    vessel(c,26,4,50,87,b)
    p('M6 38 24 22 36 33 28 55 20 63 12 79 6 66Z',sh,4.7)
    p('M75 26 90 32 94 54 88 72 79 87 70 75 74 58Z',body,4.7)
   else:
    vessel(c,34,2,34,31,b)
    p('M18 19 35 14 45 36 41 62 32 88 20 91 20 65 27 40Z',hi,5.3)
    p('M81 19 65 13 55 36 59 62 68 88 80 93 80 65 73 40Z',hi,5.3)
    p('M42 34 58 34 65 54 55 67 45 67 35 54Z',sh,4.4)
    p('M19 76 81 76 82 90 50 96 18 90Z',dark,5)
  else:
   p('M10 24 26 12 52 14 67 6 87 18 93 39 92 85 72 97 42 94 18 86 7 61Z',body,6.5)
   if rear:
    # rear quarter exposes the vessel on far-right, strap runs on near torso
    vessel(c,52,4,43,86,b)
    p('M8 24 32 11 51 20 48 47 32 58 25 76 15 92 8 80Z',body,5.2)
    p('M17 27 36 18 49 29 41 45 33 40 21 52 11 44Z',hi,4.4)
   else:
    vessel(c,7,4,48,86,b)
    p('M39 23 59 10 85 17 92 35 81 45 66 35 57 58 45 48Z',hi,5.1)
    p('M57 39 68 31 80 45 78 84 64 93Z',dark,4.7)
    p('M60 70 79 62 81 80 64 86Z',hi,4.1)
  if b=='rice_paddy':l('M13 54 25 47 M13 63 25 56 M14 72 25 65',hi,3)
  elif b=='swamp':p('M14 49 27 41 36 56 28 71 16 74Z',sh,4.2)
  elif b=='jungle':p('M13 29 23 19 36 22 31 35 24 43 12 39Z',sh,3.6)
  else:l('M13 49 25 43 M14 58 26 52 M15 67 26 60',SCR,3.4)
 elif kind=='tank':
  plate='#4e5143' if b in ('jungle','swamp') else '#777163'
  p('M6 31 15 13 37 5 60 7 81 6 96 24 96 78 83 92 55 97 21 88 5 66Z',dark,6.4)
  if rear:
   p('M25 18 46 9 70 13 84 27 83 74 67 90 33 88 18 74Z',plate,5.8)
   p('M31 23 49 16 68 20 77 31 66 42 32 42Z',hi,4.5)
   p('M29 45 69 43 79 53 78 70 62 81 32 77 25 63Z',body,4.8)
   p('M19 76 80 71 85 85 65 95 33 92 18 86Z',dark,5.4)
   if not flat:p('M8 23 24 9 43 8 54 20 46 42 29 51 10 41Z',plate,5.6);p('M8 23 24 9 43 8 54 20 33 30Z',hi,4.8)
  elif flat:
   p('M6 21 23 9 40 11 43 31 29 46 8 41Z',plate,5.8)
   p('M60 11 78 9 94 21 92 41 71 46 57 31Z',plate,5.8)
   p('M21 13 33 10 40 22 35 30 19 25Z',hi,4.1);p('M79 13 67 10 60 22 65 30 81 25Z',hi,4.1)
   p('M28 37 72 37 82 50 79 75 62 85 38 85 21 75 18 50Z',body,5.7)
   p('M32 43 68 43 74 53 69 69 31 69 26 53Z',plate,4.4)
   for x in (34,45,56,66):p(f'M{x} 51 {x+4} 51 {x+4} 65 {x} 65Z',dark,2)
   p('M16 78 84 78 84 90 64 95 36 95 16 90Z',dark,5)
   p('M29 81 40 81 40 92 29 92Z',hi,3.3);p('M60 81 71 81 71 92 60 92Z',hi,3.3)
  else:
   p('M7 23 18 10 37 6 55 17 49 43 33 50 10 40Z',plate,5.9);p('M7 22 18 10 37 6 55 17 36 27Z',hi,4.6)
   p('M18 44 47 34 59 52 56 82 28 89 8 74Z',plate,5.5)
   f('M16 49 35 40 47 49 42 65 21 76 14 67Z',body)
   p('M59 29 80 15 93 30 96 53 87 68 64 75 57 52Z',body,5.6)
   p('M61 39 84 29 90 42 85 57 62 66Z',plate,4.7)
   for x in (64,74,84):p(f'M{x} 42 {x+4} 40 {x+4} 56 {x} 58Z',dark,2)
   p('M60 70 90 61 93 80 79 92 59 97Z',plate,5.6)
   p('M63 79 73 76 73 87 63 91Z',hi,3);p('M80 74 89 70 88 81 79 85Z',hi,3)
  if b=='jungle':p('M13 24 22 13 34 17 39 29 28 39 13 35Z',sh,3.8)
  elif b=='rice_paddy':p('M10 30 29 21 44 28 38 42 21 48 11 41Z',body,4.2);l('M16 32 32 25 M17 40 33 33',hi,3)
  elif b=='swamp':p('M12 30 27 20 40 27 36 44 20 51 12 42Z',sh,4.4);p('M20 32 28 26 34 32 28 41 21 40Z',hi,3.2)
  else:p('M14 30 28 23 39 31 33 44 19 49 12 40Z',hi,4.2);l('M19 34 28 31 24 40',sh,3.3)
  if not flat:l('M17 55 31 48 M17 64 31 57 M18 73 31 65',SCR,3.6)
 else:
  skin='#9c443a';shade='#612e28';light='#c36c50';horn='#c8aa79';plate='#9a7845'
  p('M9 28 24 10 45 7 59 6 80 13 92 29 96 53 88 82 65 96 43 95 16 83 5 58Z',skin,6.4)
  f('M16 30 30 16 45 12 59 13 77 20 87 32 69 43 53 39 38 46 20 41Z',light)
  p('M8 29 4 17 16 13 17 3 28 12 38 10 50 28 37 43 22 44Z',plate,5.2)
  p('M65 15 73 4 80 15 88 10 90 22 96 29 82 43 68 40Z',plate,5.2)
  if rear:
   p('M25 28 40 17 50 24 59 17 76 28 70 49 58 60 50 54 40 61 28 49Z',skin,4.5)
   f('M30 30 41 22 48 30 40 45 31 42Z',light);f('M57 30 60 22 72 30 70 42 60 47Z',light)
   l('M50 24 50 93 M24 50 40 62 M60 62 76 50 M24 74 40 82 M60 82 76 74',shade,5)
  else:
   p('M22 44 42 40 49 52 43 66 25 62Z',skin,4.3);p('M54 47 75 39 86 49 76 63 57 65Z',skin,4.3)
   f('M25 47 40 44 45 52 34 56Z',light);f('M58 49 75 43 81 49 66 55Z',light)
   l('M47 48 52 93 M26 70 40 75 M62 76 80 68 M28 85 42 87 M62 86 79 78',shade,5)
  if b=='jungle':p('M12 30 9 15 22 12 29 3 35 18 29 32 20 44Z',body,4.2);p('M67 18 75 5 84 16 93 23 83 35 71 39Z',sh,4.1)
  elif b=='rice_paddy':p('M10 29 26 15 42 24 32 39 17 41Z',hi,4.5);p('M65 19 75 9 89 18 94 29 82 42 68 39Z',body,4.6)
  elif b=='swamp':p('M9 29 24 13 41 22 35 39 19 45Z',sh,4.6);p('M66 21 75 10 88 18 95 30 80 44 67 40Z',body,4.6)
  else:p('M8 28 8 17 21 8 35 14 44 24 34 42 17 40Z',hi,4.9);p('M65 19 73 9 87 15 94 29 83 42 67 38Z',hi,4.6)
def draw(kind,n,size,b,d):
 if n in ('head','torso') and d in (3,4,7):
  return ImageOps.mirror(draw(kind,n,size,b,{3:1,4:0,7:5}[d]))
 if n in ('head','torso') and d!=1:
  c=Vector()
  if n=='head':directional_head(kind,c,b,d)
  else:directional_torso(kind,c,b,d)
  return c.out(size)
 if n.startswith('foot'):
  # Underlying original atlas poses: tank left/right point opposite;
  # bomber varies by viewing direction; devil has dedicated straight rear.
  if kind=='devil' and d==6:
   c=Vector();p=c.p;sh,body,hi,dark=PAL[b]
   p('M15 7 85 7 85 39 93 55 93 93 7 93 7 55 15 39Z',dark,7.8)
   p('M18 10 82 10 82 41 18 41Z',sh,6.3)
   p('M9 46 91 46 91 63 9 63Z',body,4.8);p('M9 63 91 63 91 91 9 91Z',dark,5)
   return c.out(size)
  im=draw_diagonal(kind,n,size,b)
  if kind=='tank':return ImageOps.mirror(im) if n=='foot_right' else im
  return ImageOps.mirror(im) if d in (3,4,5) else im
 return draw_diagonal(kind,n,size,b)
def generate(kind):
 from concurrent.futures import ThreadPoolExecutor
 data=DATA[kind];source=Image.open(R/data['atlas'].removeprefix('res://'));outdir=SKINS/'variants'
 for b in ('jungle','rice_paddy','swamp','rocks'):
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
 p=argparse.ArgumentParser();p.add_argument('kind',nargs='*',default=['bomber','tank','devil']);a=p.parse_args()
 for k in a.kind:generate(k)
