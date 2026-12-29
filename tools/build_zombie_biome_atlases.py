"""Vector redraw in native orthographic axes and line weights.
Native eight-direction atlas generator, approved control style. No donor pixel compositing."""
from PIL import Image,ImageOps
from pathlib import Path
import json,tempfile
import subprocess
R=Path(__file__).resolve().parents[1]
DATA=json.loads((R/'assets/characters/skeletons/index.json').read_text())['skins']['zombie']
ORDER=['torso','pelvis','head','upper_arm_left','forearm_left','hand_left','upper_arm_right','forearm_right','hand_right','thigh_left','shin_left','foot_left','thigh_right','shin_right','foot_right']
INK='#0b0c08';SKIN='#a3a087';SHADE='#77765e';LIGHT='#c7bfa2';SCR='#e4d7b4'
PALETTES={'rice_paddy':('#776b46','#948260','#554b34','#bfb18a','#3e392b'),
          'swamp':('#50574a','#727967','#383f34','#a7aa8b','#292f29'),
          'jungle':('#5c6144','#7d8058','#393d2a','#c0b785','#25291e'),
          'rocks':('#9c937b','#beb297','#686657','#dbceb0','#37382e')}
def draw(name,size,kind,direction=1):
 w,h=size;items=[]
 # strokes are independently sized to original; don't use a fixed physical pixel weight.
 outer=6.0 if name in ('head','torso') else 8.6 if name.startswith(('hand','foot','thigh','shin','upper_arm','forearm')) else 7
 def p(d,f,sw=outer,stroke=INK):items.append(f'<path d="{d}" fill="{f}" stroke="{stroke if sw else "none"}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>')
 def fill(d,f):p(d,f,0)
 def l(d,c=INK,sw=4.2):p(d,'none',sw,c)
 body,mid,shadow,hi,dark=PALETTES[kind]
 L=name.endswith('left')
 if name in ('head','torso') and direction in (3,4,7):
  return ImageOps.mirror(draw(name,size,kind,{3:1,4:0,7:5}[direction]))
 if name=='head' and direction!=1:
  # Source poses: 0 profile, 2 front, 5 rear-quarter, 6 back. No eyes
  # on the rear view. The crown and face planes shift, not just scale.
  rear=direction>=5;flat=direction in (2,6)
  seam=50 if flat else (63 if direction==0 else 41)
  if flat:
   p('M17 37 40 22 60 22 83 37 83 80 63 95 37 95 17 80Z',SHADE if rear else SKIN,5.7)
   fill('M22 40 40 27 60 27 78 40 78 77 61 90 39 90 22 77Z',SKIN if rear else '#b1ad94')
   if not rear:
    p('M31 69 43 69 43 81 31 81Z',INK,0);p('M57 69 69 69 69 81 57 81Z',INK,0)
  else:
   p(f'M15 36 52 19 83 28 87 75 69 92 {seam} 96 16 79Z',SHADE if rear else SKIN,5.7)
   p(f'M15 36 {seam} 48 {seam} 95 16 79Z',SHADE,4.7)
   fill(f'M22 44 {seam-8} 52 {seam-7} 85 23 76Z',SKIN if rear else '#918e73')
   if not rear:p('M70 66 81 62 81 75 70 80Z',INK,0)
  if kind=='rice_paddy':
   if flat:
    p('M4 48 22 30 50 4 78 30 96 48 96 55 77 62 50 67 23 62 4 55Z',body,5.5)
    fill('M9 48 49 9 49 59 23 57Z',shadow);fill('M50 9 92 48 77 57 50 59Z',mid)
    p('M4 48 23 53 50 59 77 53 96 48 96 55 77 62 50 67 23 62 4 55Z',mid,4.9)
    l('M17 45 35 27 M22 46 41 27 M28 46 45 28',SCR,2.7)
   else:
    p('M4 53 24 31 49 4 73 23 95 45 96 56 77 65 49 71 20 73 4 65Z',body,5.5)
    fill('M9 53 25 36 49 9 42 46 20 65 9 61Z',shadow);fill('M49 9 72 26 88 43 64 44 43 46Z',mid)
    p('M4 53 20 60 49 57 70 47 95 45 96 54 77 62 49 70 20 73 4 65Z',mid,4.9)
    l('M13 49 30 35 M17 51 35 36 M22 51 40 37',SCR,2.7)
  elif kind=='swamp':
   if flat:
    p('M12 32 19 18 39 5 61 5 81 18 88 32 86 47 73 40 63 50 50 42 38 51 26 41 13 47Z','#36392d',5.7)
    fill('M16 31 23 21 41 10 59 10 77 21 82 32 63 39 50 34 36 40 22 36Z','#63644c')
   else:
    p('M10 28 34 10 55 4 82 16 93 29 91 43 81 37 78 46 69 40 57 51 49 41 41 50 32 41 28 65 17 74 10 62Z','#36392d',5.7)
    fill('M16 28 36 14 55 8 80 19 88 28 62 39 48 34 35 40 23 49 15 56Z','#63644c')
   l('M17 35 30 25 M15 45 30 33 M15 55 28 42',SCR,3)
  elif kind=='jungle':
   if flat:
    p('M8 32 18 15 38 5 62 5 82 15 92 32 92 52 79 60 50 63 21 60 8 52Z',body,5.5)
    fill('M14 31 21 20 39 10 61 10 79 20 86 31 70 39 30 39Z',mid)
    p('M8 43 23 38 50 41 77 38 92 43 92 52 79 59 50 61 21 59 8 52Z',hi,4.5)
   else:
    p('M7 39 17 20 39 7 62 5 81 19 90 36 96 46 82 56 66 56 42 67 18 70 7 59Z',body,5.7)
    fill('M13 36 23 23 40 12 61 10 77 23 83 37 58 45 35 43 15 53Z',mid)
    p('M9 56 34 44 66 38 91 42 96 46 82 56 66 56 42 66 18 69 7 59Z',hi,4.5)
   p('M11 28 4 16 12 8 24 20 28 34Z','#4a5935',3);l('M10 18 24 31',SCR,2.6)
  else:
   p('M12 32 20 20 40 9 61 10 83 22 89 34 87 51 73 45 60 52 42 47 25 53 13 47Z','#504b3a',5.5)
   fill('M18 30 24 23 41 13 60 14 80 24 83 34 61 40 42 34 20 42Z','#81745b')
   if flat:p('M14 39 39 43 61 43 86 39 86 54 60 58 40 58 14 54Z',hi,4.5)
   else:p('M13 39 42 50 86 36 88 51 43 65 14 54Z',hi,4.5)
   p('M13 41 5 47 8 61 17 56 19 45Z',mid,3.8)
 elif name=='head':
  # Original diagonal face: large left plane, slanted bare square eyes, no mouth.
  # Headwear ends high enough to preserve face; hat has a near/far tilted ellipse.
  p('M26 50 51 24 83 29 86 76 81 87 55 96 30 88 23 72Z',SKIN,5.5)
  p('M26 50 39 44 43 90 30 88 23 72Z',SHADE,4.4)
  fill('M42 54 48 52 50 88 44 90Z',LIGHT)
  p('M53 70 62 67 62 79 53 82Z',INK,0)
  p('M70 64 79 61 79 73 70 76Z',INK,0)
  if kind=='rice_paddy':
   # Asymmetric conical woven hat: three-dimensional angled brim, cut/bent edge.
   p('M5 53 22 36 48 5 69 18 85 31 96 42 95 52 82 58 64 61 43 70 19 73 5 65Z',body,5.5)
   fill('M9 53 24 38 48 9 42 47 18 63 8 61Z',shadow)
   fill('M48 9 69 22 89 40 62 40 42 47Z',mid)
   p('M5 53 22 60 45 56 65 46 94 41 95 50 81 57 65 60 43 69 19 72 5 65Z',mid,4.9)
   l('M13 49 30 35 M17 51 35 36 M22 51 40 37',SCR,2.7)
   l('M44 21 55 22 61 33',hi,2.3)
   l('M24 64 43 58',hi,2.5)
  elif kind=='jungle':
   p('M7 39 17 20 39 7 62 5 81 19 90 36 96 46 82 56 66 56 42 67 18 70 7 59Z',body,5.7)
   fill('M13 36 23 23 40 12 61 10 77 23 83 37 58 45 35 43 15 53Z',mid)
   p('M9 56 34 44 66 38 91 42 96 46 82 56 66 56 42 66 18 69 7 59Z',hi,4.5)
   p('M11 28 4 16 12 8 24 20 28 34Z','#4a5935',3);l('M10 18 24 31',SCR,2.6)
   l('M14 39 29 26 M13 48 29 35 M15 55 28 45',SCR,2.7)
  elif kind=='rocks':
   p('M12 32 20 20 40 9 61 10 83 22 89 34 87 51 73 45 60 52 42 47 25 53 13 47Z','#504b3a',5.5)
   fill('M18 30 24 23 41 13 60 14 80 24 83 34 61 40 42 34 20 42Z','#81745b')
   p('M13 39 42 50 86 36 88 51 43 65 14 54Z',hi,4.5)
   p('M13 41 5 47 8 61 17 56 19 45Z',mid,3.8)
  else:
   # Broad angular, dark matted scalp. Exposed side plane deliberately low
   # contrast, hairline is torn silhouette rather than a smooth comic haircut.
   p('M10 28 34 10 55 4 82 16 93 29 91 43 81 37 78 46 69 40 57 51 49 41 41 50 32 41 28 65 17 74 10 62Z','#36392d',5.7)
   fill('M16 28 36 14 55 8 80 19 88 28 62 39 48 34 35 40 23 49 15 56Z','#63644c')
   fill('M36 14 55 8 80 19 62 28 43 25Z','#85816a')
   l('M17 37 29 26 M15 47 30 34 M15 57 28 44',SCR,3)
   p('M16 66 23 62 29 73 25 86 15 78Z',SHADE,3.8)
 elif name=='torso' and direction!=1:
  rear=direction>=5;flat=direction in (2,6)
  p('M7 25 24 10 45 15 65 5 86 18 94 34 94 84 85 92 75 84 63 96 52 87 40 98 18 91 6 84Z',body)
  if not flat:fill('M11 28 25 18 37 32 36 91 10 81Z',shadow)
  else:fill('M12 28 25 17 43 24 42 91 18 88 11 81Z',shadow)
  if rear:
   p('M24 13 39 7 64 7 79 17 64 26 38 25Z',shadow,4.7)
   l('M16 31 48 36 82 29',dark,4.8)
   if kind=='swamp':
    p('M23 18 37 21 53 56 66 21 79 18 76 37 64 65 70 86 37 91 37 67 24 39Z',dark,5)
    l('M31 25 49 56 69 27',hi,3.4)
   elif kind=='rocks':p('M55 44 78 39 79 63 56 69Z',hi,4);l('M61 52 74 48 M67 45 67 62','#925e43',4)
   elif kind=='jungle':p('M18 43 37 36 45 60 25 72Z',mid,4.2)
   else:l('M45 37 42 86',dark,4.4)
  else:
   p('M24 11 42 17 49 34 31 39 16 26Z',hi,4.5);p('M65 6 84 19 76 31 56 43 48 31Z',mid,4.5)
   if kind=='swamp':
    p('M27 12 39 14 45 46 66 42 72 12 83 19 81 49 88 83 69 91 47 87 34 94 26 83 30 49Z',body,5.8)
    p('M34 19 43 19 44 33 34 34Z',hi,3.8);p('M72 20 81 19 79 32 70 33Z',hi,3.8)
    p('M43 47 71 43 77 65 42 70Z',shadow,4.0)
   else:
    l('M48 36 42 90',INK,4.2)
    if kind=='rice_paddy':
     for x,y in [(51,46),(50,59),(49,72)]:p(f'M{x} {y}h5v5h-5Z',dark,0)
     p('M67 68 81 62 90 75 86 87 76 81 67 89Z',SKIN,3.4)
    elif kind=='rocks':
     p('M61 44 84 39 84 65 60 70Z',hi,4);l('M64 54 80 51 M72 45 72 64','#925e43',4)
    else:
     p('M62 43 87 37 87 59 63 66Z',shadow,4.6);p('M62 43 87 37 87 44 62 50Z',hi,3.7)
  l('M13 43 24 38 M13 50 25 45 M13 57 25 52',SCR,2.7)
 elif name=='torso':
  # Native isometric slice: side wall occupies ~1/3, front wall is broader.
  if kind=='rice_paddy':
   p('M7 25 24 10 45 15 65 5 86 18 94 34 94 84 85 92 75 84 63 96 52 87 40 98 18 91 6 84Z',body)
   fill('M11 28 25 18 37 32 36 91 10 81Z',shadow)
   p('M24 11 42 17 49 34 31 39 16 26Z',hi,4.5)
   p('M65 6 84 19 76 31 56 43 48 31Z',mid,4.5)
   l('M48 36 42 90',INK,4.2)
   for x,y in [(51,46),(50,59),(49,72)]:p(f'M{x} {y}h5v5h-5Z',dark,0)
   # Torn outer shirt with distinct hem and rolled sleeves, not pockets.
   p('M67 68 81 62 90 75 86 87 76 81 67 89Z',SKIN,3.4)
   l('M17 43 27 38 M17 50 27 45 M17 57 27 52',hi,2.8)
  elif kind in ('jungle','rocks'):
   if kind=='jungle':
    p('M7 25 24 10 45 15 65 5 86 18 94 34 94 84 85 92 75 84 63 96 52 87 40 98 18 91 6 84Z',body)
    fill('M11 28 25 18 37 32 36 91 10 81Z',shadow)
    p('M24 11 42 17 49 34 31 39 16 26Z',hi,4.5);p('M65 6 84 19 76 31 56 43 48 31Z',mid,4.5)
    l('M48 36 42 90',INK,4.2)
    p('M62 43 87 37 87 59 63 66Z',shadow,4.6);p('M62 43 87 37 87 44 62 50Z',hi,3.7)
    p('M14 58 29 48 41 61 29 76 15 71Z',mid,4)
    l('M15 42 26 36 M15 48 27 42 M16 54 27 48',SCR,2.7)
   else:
    p('M7 25 24 10 45 15 65 5 86 18 94 34 92 78 79 90 70 85 62 97 48 91 36 96 18 88 7 80Z',body)
    fill('M11 28 25 18 37 32 36 91 10 81Z',shadow)
    p('M24 11 42 17 49 34 31 39 16 26Z',hi,4.5);p('M65 6 84 19 76 31 56 43 48 31Z',mid,4.5)
    l('M48 36 42 90',INK,4.2)
    p('M61 44 84 39 84 65 60 70Z',hi,4);l('M64 54 80 51 M72 45 72 64','#925e43',4)
    p('M12 54 27 47 30 69 17 78Z',SKIN,3.7);l('M15 56 26 52 M16 63 28 59',SCR,3)
  else:
   p('M7 24 25 11 46 15 67 8 87 20 95 33 94 85 82 94 70 88 58 96 44 89 35 97 8 86Z',mid)
   fill('M12 28 29 19 39 32 36 92 13 83Z',shadow)
   # Heavy broad dungaree bib and wide braces with large block buckles.
   p('M27 12 39 14 45 46 66 42 72 12 83 19 81 49 88 83 69 91 47 87 34 94 26 83 30 49Z',body,5.8)
   p('M34 19 43 19 44 33 34 34Z',hi,3.8)
   p('M72 20 81 19 79 32 70 33Z',hi,3.8)
   p('M43 47 71 43 77 65 42 70Z',shadow,4.0)
   l('M49 51 67 48',hi,3)
   l('M12 40 24 34 M12 47 24 41 M12 54 24 48',SCR,2.7)
 elif name=='pelvis':
  p('M6 22 78 9 93 27 92 69 72 85 59 78 45 91 32 77 13 88Z',dark)
  p('M7 22 78 10 91 24 89 42 47 48 7 41Z',body,5)
  p('M42 30 58 28 58 43 43 46Z',hi,4)
 elif name.startswith('upper_arm'):
  if L:
   a='M28 10 67 4 91 24 88 40 67 65 64 93 49 97 24 88 17 59 7 39Z';s='M28 10 67 4 91 24 82 45 66 43 57 56 42 48 33 58 7 39Z';facet='M29 15 67 9 83 23 64 31 42 28 20 40Z'
  else:
   a='M14 12 48 4 74 15 84 43 78 59 91 80 76 95 49 98 33 90 38 63 14 52 7 34Z';s='M14 12 48 4 74 15 84 43 70 51 57 43 44 57 30 47 14 52 7 34Z';facet='M17 15 48 9 69 19 74 31 54 28 34 32 16 43Z'
  p(a,SKIN,8.5);p(s,body,8)
  fill(facet,mid)
  if L:l('M18 29 42 15 M16 38 41 24 M20 46 35 36',SCR,3.8)
  if kind=='rice_paddy':
   # Actual folded sleeve band, single thick border.
   p('M13 36 39 29 72 40 63 52 40 48 20 57Z',mid,5.4)
  else:
   fill('M34 68 44 62 42 91 31 86Z',SHADE)
 elif name.startswith('forearm'):
  a='M30 7 88 24 62 52 76 87 48 98 18 89 7 54Z' if L else 'M10 23 70 6 76 39 90 61 77 92 46 98 14 87 22 57Z'
  p(a,SKIN,8.4)
  fill('M34 15 68 24 47 51 60 86 45 90 28 85 18 53Z' if L else 'M18 27 45 18 50 39 37 56 34 87 23 83 30 57Z',SHADE)
  if kind=='swamp':p('M23 51 64 46 74 60 29 66Z',shadow,5);l('M31 55 63 51',hi,3)
  elif kind=='rocks':p('M17 43 70 35 79 65 25 78Z',hi,5);l('M23 51 72 44 M25 63 75 55',shadow,4)
 elif name.startswith('hand'):
  a='M22 13 68 6 88 22 96 58 80 77 75 65 71 90 52 96 34 93 30 80 24 89 12 76 6 52Z' if L else 'M26 6 76 13 89 32 95 60 83 85 64 94 45 94 35 88 24 76 15 81 5 55 10 29Z'
  p(a,SKIN,8.4)
  fill('M23 18 41 15 33 60 18 74 12 51Z' if L else 'M27 13 42 15 34 56 20 74 12 55 16 32Z',SHADE)
  l('M33 70 38 89 M55 71 58 91 M75 50 82 76' if L else 'M28 65 23 79 M50 73 46 91 M72 66 67 89',INK,7)
 elif name.startswith('thigh'):
  # Angular worn cloth on native block segments.
  a='M7 20 79 6 93 30 91 89 74 80 59 98 42 83 24 94 9 83Z' if L else 'M23 6 90 22 95 46 91 91 70 84 54 98 38 84 20 94 8 72 8 27Z'
  p(a,body,8.4);fill('M14 24 31 28 29 82 15 87Z' if L else 'M15 28 34 31 34 82 19 87Z',shadow)
  if kind=='swamp':
   p('M15 34 79 24 81 41 18 52Z' if L else 'M18 24 84 35 83 50 19 40Z',mid,5)
   # fewer fine details; distinctive stitched fabric patch.
   p('M49 58 73 53 76 73 51 79Z',hi,4)
  else:
   l('M15 31 73 17' if L else 'M20 20 80 33',dark,5)
   fill('M39 54 68 47 62 61 39 68Z',mid)
 elif name.startswith('shin'):
  a='M19 18 75 7 91 26 78 85 63 96 28 92 12 77Z' if L else 'M22 6 79 23 86 60 77 87 39 96 18 80 11 41Z'
  p(a,SKIN,7.8)
  if kind=='rice_paddy':
   p('M18 18 75 7 91 26 82 44 68 37 56 51 40 40 27 51 12 39Z' if L else 'M22 6 79 23 86 46 69 53 58 42 42 52 25 44 11 38Z',body,7.2)
   fill('M26 56 42 64 35 88 22 81Z',SHADE)
  elif kind=='rocks':
   p('M16 18 72 7 89 26 80 46 66 40 51 53 36 44 20 53 13 37Z',body,7.2);p('M17 58 76 48 80 74 65 89 26 86 14 74Z',hi,5.4);l('M21 63 76 56 M23 75 71 68',shadow,4)
  else:
   p(a,body,7.8)
   fill('M25 25 44 27 37 86 22 80Z',shadow)
   p('M15 75 71 60 79 78 65 95 28 91 12 77Z',dark,5)
   l('M23 80 42 67',SCR,3.5)
 elif name.startswith('foot') and direction in (2,6):
  p('M15 6 85 6 85 44 94 60 94 92 6 92 6 60 15 44Z',dark,7.8)
  p('M18 9 82 9 82 42 18 42Z',shadow,6.3)
  p('M13 46 87 46 91 61 9 61Z',hi if direction==2 else body,4.8)
  p('M8 62 92 62 92 90 8 90Z',dark,5)
  if kind=='rice_paddy':
   p('M10 47 89 47 91 65 87 84 13 84 9 65Z',SKIN,5.9);l('M18 53 50 74 82 53',dark,7)
  else:
   l('M17 68 33 68 M17 78 33 78' if L else 'M67 68 83 68 M67 78 83 78',SCR,4.4)
 elif name.startswith('foot'):
  # Both feet in the same native 3/4 world direction; blocky wood/leather sandals vs work boots.
  if kind=='rice_paddy':
   p('M9 9 56 5 58 38 92 49 95 72 68 94 28 91 5 76 5 49Z',dark,7.8)
   p('M10 48 54 35 89 49 66 68 9 62Z',SKIN,5.8)
   p('M8 62 65 72 93 52 94 73 66 92 27 90 6 76Z',body,6)
   p('M18 44 29 40 69 61 59 68 27 54 14 58Z',dark,4)
   fill('M13 15 47 12 49 33 15 40Z',SHADE)
  else:
   p('M12 7 58 5 58 35 92 48 95 74 66 94 8 79 5 50Z',dark,7.8)
   p('M13 9 54 8 55 36 89 47 66 64 8 49Z',shadow,6.3)
   p('M58 44 73 40 88 47 66 57Z',hi,3.5)
   l('M13 59 32 47 M13 69 32 57 M13 77 29 66' if L else 'M75 68 88 59 M75 77 88 68',SCR,4.4)
 else:raise KeyError(name)
 if name.startswith('foot') and direction in (3,4,5):items=['<g transform="translate(100 0) scale(-1 1)">',''.join(items),'</g>']
 svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 100 100" preserveAspectRatio="none">'+''.join(items)+'</svg>'
 with tempfile.TemporaryDirectory(prefix='lotus-svg-') as td:
  fp=Path(td)/'part.svg';fp.write_text(svg);png=fp.with_suffix('.png')
  subprocess.run(['inkscape',str(fp),'--export-type=png','--export-filename='+str(png),'--export-width='+str(w*4),'--export-height='+str(h*4)],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,check=True)
  return Image.open(png).convert('RGBA').resize((w,h),Image.Resampling.LANCZOS)
def generate():
 from concurrent.futures import ThreadPoolExecutor
 source=Image.open(R/DATA['atlas'].removeprefix('res://'))
 outdir=R/'assets/characters/skeletons/variants'
 for kind in PALETTES:
  atlas=Image.new('RGBA',source.size);regions={}
  for d,parts in DATA['directions'].items():
   for name,info in parts.items():
    r=tuple(info['independent_rect'])
    if r not in regions:regions[r]=(name,(r[2],r[3]),kind,int(d))
  with ThreadPoolExecutor(max_workers=4) as pool:
   for r,im in zip(regions,pool.map(lambda args:draw(*args),regions.values())):
    assert im.getbbox();atlas.paste(im,(r[0],r[1]))
  atlas.save(outdir/f'zombie_{kind}.webp',lossless=True,quality=95,method=5,exact=True)
  print(kind,len(regions),flush=True)
if __name__=='__main__':generate()
