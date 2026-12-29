from pathlib import Path
from PIL import Image,ImageOps
import json,subprocess,tempfile
R=Path(__file__).resolve().parents[1]
DATA=json.loads((R/'assets/characters/skeletons/index.json').read_text())['skins']['screamer']
ORDER=['torso','pelvis','head','upper_arm_left','forearm_left','hand_left','upper_arm_right','forearm_right','hand_right','thigh_left','shin_left','foot_left','thigh_right','shin_right','foot_right']
INK='#0b0c08';SKIN='#a3a087';SHADE='#77765e';LIGHT='#c7bfa2';SCR='#e4d7b4'
def draw(name,size,kind,direction=1):
 w,h=size;items=[];outer=6.7 if name in ('head','torso') else 8.6
 def p(d,f,sw=outer,stroke=INK):items.append(f'<path d="{d}" fill="{f}" stroke="{stroke if sw else "none"}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>')
 def fill(d,f):p(d,f,0)
 def l(d,c=INK,sw=4.2):p(d,'none',sw,c)
 body,mid,shadow,hi,dark={
  'swamp':('#5c6250','#7e8065','#3a4234','#a8ab85','#30392d'),
  'rocks':('#76654c','#9c8562','#504432','#c7b38b','#3e392b'),
  'jungle':('#515a3c','#7e8055','#393f2a','#c0b785','#272c1f'),
  'rice_paddy':('#88754c','#a18e62','#5b5035','#c6b586','#454035')
 }[kind];L=name.endswith('left')
 if name in ('head','torso') and direction in (3,4,7):
  return ImageOps.mirror(draw(name,size,kind,{3:1,4:0,7:5}[direction]))
 if name=='head' and direction!=1:
  rear=direction>=5;flat=direction in (2,6)
  # Distinct throat silhouettes, visible even from behind.
  if kind=='swamp':
   p('M26 66 47 60 75 62 89 76 85 91 65 98 48 94 32 91 22 78Z','#875f80',6.5)
   fill('M32 71 47 65 62 73 59 88 43 90 30 82Z','#ad83a1');fill('M65 70 76 67 83 77 80 89 66 92Z','#6a4965')
  elif kind=='rocks':
   p('M31 66 60 59 76 66 81 80 76 92 61 98 43 92 29 81Z','#80566f',6)
   fill('M37 70 56 65 68 70 72 80 61 87 43 84Z','#b07e98')
  elif kind=='jungle':
   p('M24 64 48 57 77 65 88 78 81 93 58 98 31 91 20 77Z','#805e79',6.5)
   fill('M30 70 48 62 70 70 77 80 57 88 37 84Z','#ac809c');l('M38 71 48 66','#c39cb6',3)
  else:
   p('M29 63 48 61 70 64 86 77 80 93 61 98 35 92 25 80Z','#90617b',6)
   fill('M35 69 48 66 69 71 76 80 64 89 42 86Z','#b3859e')
  if flat:
   if rear:
    p('M14 15 36 4 64 4 86 15 91 53 73 67 61 59 50 70 39 59 27 67 9 53Z',SHADE,6.8)
    fill('M20 18 38 9 62 9 80 18 78 48 61 55 50 59 39 55 22 48Z','#97947c')
    l('M20 31 32 23 M20 41 32 33 M68 23 80 31 M68 33 80 41',SCR,3.8)
   else:
    p('M12 17 35 3 65 3 88 17 93 48 83 62 70 70 30 70 17 62 7 48Z',SKIN,6.8)
    p('M12 17 35 3 65 3 88 17 65 27 35 27Z',LIGHT,5.5)
    p('M26 31 40 31 40 44 26 44Z',INK,0);p('M60 31 74 31 74 44 60 44Z',INK,0)
    p('M35 48 65 48 65 67 35 67Z',INK,3.8);fill('M40 60 60 60 60 64 40 64Z','#a26a8b')
  elif rear:
   p('M9 17 57 4 89 17 93 50 83 62 63 66 54 57 45 68 34 62 10 54Z',SHADE,6.8)
   p('M9 17 57 4 89 17 34 31Z',LIGHT,5.5)
   fill('M37 33 86 21 87 49 69 59 56 51 46 61 37 57Z','#97947c')
   l('M17 29 30 21 M17 38 31 30 M17 47 31 39',SCR,3.8)
  else:
   p('M8 16 58 4 89 16 94 49 83 55 85 68 61 74 50 62 35 66 10 55Z',SKIN,6.8)
   p('M8 16 45 29 45 64 10 55Z',SHADE,5)
   p('M8 16 58 4 89 16 45 29Z',LIGHT,5.5)
   p('M64 31 77 27 78 40 65 44Z',INK,0)
   p('M59 50 82 44 83 65 61 71Z',INK,3.8);fill('M64 61 78 57 79 64 65 67Z','#9a6386')
  if kind in ('swamp','jungle'):
   if flat:
    p('M13 18 32 8 42 10 35 26 26 41 16 35Z',shadow,4.5)
    fill('M19 18 32 12 35 17 25 31 19 29Z',mid)
   else:
    p('M8 18 27 10 43 9 44 19 34 28 31 49 25 42 21 55 12 50Z',shadow,4.5);fill('M13 18 27 13 38 12 32 23 19 31 13 38Z',mid)
   l('M14 32 25 24 M14 41 25 33 M16 49 24 42',SCR,3.2)
  elif kind=='rocks':
   if flat:p('M12 18 39 21 61 21 88 18 88 29 61 31 39 31 12 29Z',hi,4.4)
   else:p('M9 17 58 5 88 16 89 28 77 24 58 30 49 25 32 36 10 29Z',hi,4.5)
   l('M18 22 31 21 M48 13 48 24',SCR,3.4)
  else:
   if flat:p('M12 18 35 20 65 20 88 18 88 27 65 29 35 29 12 27Z',body,4.5)
   else:p('M9 17 34 24 58 9 88 15 89 23 59 20 34 34 10 27Z',body,4.5)
   l('M18 23 31 27',hi,3.5)
 elif name=='head':
  # Voice sac is the same species cue but different silhouette: irregular
  # double lobes in swamp, shrunken asymmetric sack in dry terrain.
  if kind=='swamp':
   p('M35 64 57 59 81 66 91 81 88 92 69 98 52 96 37 86 31 76Z','#875f80',6.5)
   fill('M42 70 56 65 67 72 66 86 50 89 39 81Z','#ad83a1')
   fill('M69 68 80 70 85 81 81 89 69 93 69 83Z','#6a4965')
   l('M67 71 63 81 68 92','#563a50',3.4)
  elif kind=='jungle':
   p('M24 64 48 57 77 65 88 78 81 93 58 98 31 91 20 77Z','#805e79',6.5)
   fill('M30 70 48 62 70 70 77 80 57 88 37 84Z','#ac809c');l('M38 71 48 66','#c39cb6',3)
  elif kind=='rice_paddy':
   p('M29 63 48 61 70 64 86 77 80 93 61 98 35 92 25 80Z','#90617b',6)
   fill('M35 69 48 66 69 71 76 80 64 89 42 86Z','#b3859e')
  else:
   p('M38 66 65 58 79 66 83 80 79 91 64 97 48 94 35 82Z','#80566f',6)
   fill('M42 70 57 64 69 69 74 79 64 87 49 85Z','#b07e98')
   l('M45 75 55 71','#c294a9',3.6)
  # Cubical native face, mouth opening retained.
  p('M8 16 58 4 89 16 94 49 83 55 85 68 61 74 50 62 35 66 10 55Z',SKIN,6.8)
  p('M8 16 32 25 36 66 10 55Z',SHADE,5)
  p('M8 16 58 4 89 16 33 31Z',LIGHT,5.5)
  p('M33 31 89 16 94 49 83 55 85 68 61 74 50 62 35 66Z',SKIN,6)
  p('M45 34 56 31 57 43 46 46Z',INK,0);p('M71 27 82 24 83 36 72 40Z',INK,0)
  p('M52 51 77 44 80 64 58 70Z',INK,3.8);fill('M61 61 75 56 76 63 61 67Z','#9a6386')
  if kind=='swamp':
   p('M8 18 27 10 43 9 44 19 34 28 31 49 25 42 21 55 12 50Z','#4a5236',4.5)
   fill('M13 18 27 13 38 12 32 23 19 31 13 38Z','#879164')
   l('M14 37 24 29 M14 45 25 36 M16 52 24 45',SCR,3.2)
  elif kind=='jungle':
   p('M8 18 27 10 43 9 44 19 34 28 31 49 25 42 21 55 12 50Z','#4a5236',4.5)
   fill('M13 18 27 13 38 12 32 23 19 31 13 38Z','#879164')
   p('M10 19 5 9 16 4 24 14 29 24Z',body,4);l('M12 12 27 23',hi,3)
   l('M14 37 24 29 M14 45 25 36 M16 52 24 45',SCR,3.2)
  elif kind=='rice_paddy':
   p('M9 17 34 24 58 9 88 15 89 23 59 20 34 34 10 27Z',body,4.5)
   l('M18 23 31 27',hi,3.5);p('M10 25 7 36 17 45 21 33Z',mid,3.6)
  else:
   p('M9 17 58 5 88 16 89 28 77 24 58 30 49 25 32 36 10 29Z','#a99a7c',4.5)
   l('M17 22 32 20 M48 12 48 25 M68 12 69 23','#e4d6b7',4)
   p('M8 27 21 31 20 47 11 40Z',hi,3.6)
 elif name=='torso' and direction!=1:
  rear=direction>=5;flat=direction in (2,6)
  p('M14 30 27 13 51 8 77 15 87 35 91 59 77 67 69 79 77 93 49 98 16 91 16 70 5 57Z',body,6.8)
  p('M37 9 56 5 70 9 74 25 53 33 36 26Z','#80576e',4.8);fill('M42 11 56 9 67 13 65 19 48 21Z','#b185a2')
  fill('M10 31 26 19 39 24 35 72 20 88 20 67 9 56Z',shadow)
  if rear:
   # Recognizable original back pack. Hand drawn variants with unique cases.
   if flat:
    p('M18 28 47 18 80 29 83 76 47 88 16 74Z',dark,6)
    p('M24 34 47 27 74 34 77 69 48 80 22 68Z',mid,5)
    p('M36 8 44 4 44 23 37 27Z',hi,4)
    if kind=='swamp':p('M30 47 65 43 68 66 32 71Z',shadow,4.5)
    elif kind=='rocks':p('M30 43 65 40 65 61 30 66Z',hi,4)
    elif kind=='rice_paddy':l('M29 46 68 43 M30 54 68 51 M32 62 70 59',hi,3.5)
    else:l('M35 45 36 67 M47 44 48 67 M59 44 60 67',shadow,4)
   else:
    p('M34 22 61 12 86 25 90 73 65 84 34 71Z',dark,6)
    p('M41 25 61 20 80 30 83 67 65 76 41 67Z',mid,5)
    p('M54 4 62 2 62 23 55 25Z',hi,4)
    if kind in ('swamp','rocks'):p('M48 42 76 38 79 59 50 64Z',shadow if kind=='swamp' else hi,4.5)
    else:l('M48 42 73 38 M49 50 74 46 M50 58 75 54',hi,3.5)
  else:
   if flat:
    p('M17 23 29 16 37 24 36 45 25 70 18 87 10 82 18 60 25 42Z',hi,5.5)
    p('M83 23 71 16 63 24 64 45 75 70 82 87 90 82 82 60 75 42Z',hi,5.5)
    p('M37 46 63 43 71 69 60 63 50 78 39 65 30 69Z',mid,4.6)
   else:
    p('M11 32 27 18 39 23 50 38 40 55 30 70 18 88 12 81 24 63 32 48 31 37 19 40Z',hi,5.4)
    p('M60 38 79 34 87 53 76 61 71 75 63 66 55 73 49 59Z',mid,4.6)
  p('M16 80 49 85 75 80 79 93 48 96 16 91Z',dark,5);l('M21 85 43 89',hi,3)
 elif name=='torso':
  # Native torso is twisted and strongly asymmetric; biological collar remains.
  p('M14 30 27 13 51 8 77 15 87 35 91 59 77 67 69 79 77 93 49 98 16 91 16 70 5 57Z',body,6.8)
  p('M37 9 56 5 70 9 74 25 53 33 36 26Z','#80576e',4.8)
  fill('M42 11 56 9 67 13 65 19 48 21Z','#b185a2')
  fill('M10 31 26 19 39 24 35 72 20 88 20 67 9 56Z',shadow)
  if kind=='swamp':
   p('M12 30 28 16 44 24 57 50 48 72 31 90 18 87 30 66 38 50 28 32 10 45Z',dark,5.5)
   p('M21 32 30 26 40 36 44 47 41 58 26 71 24 61 35 49Z',hi,3.2)
   p('M66 46 85 41 88 58 77 68 70 63 61 74 55 62Z','#525e3d',5)
   l('M69 48 81 46',SCR,2.7)
   p('M16 79 46 84 73 78 79 91 48 96 17 90Z',shadow,5)
  elif kind=='jungle':
   p('M11 32 27 16 43 26 51 42 40 59 28 68 18 88 12 81 23 62 32 47 30 36 18 41Z',hi,5.4)
   p('M57 35 82 29 87 50 69 58 58 51Z',shadow,4.8)
   p('M59 35 81 29 85 38 60 45Z',mid,3.5)
   p('M16 79 45 85 74 77 79 92 48 96 17 91Z',dark,5)
  elif kind=='rice_paddy':
   p('M11 32 27 18 41 23 53 41 72 53 85 60 72 76 57 65 36 48 25 70 18 88 12 81 24 63 32 48 31 37 19 40Z',hi,5.4)
   l('M26 33 42 40 63 58 75 62',shadow,4)
   p('M15 81 49 85 75 80 79 93 48 96 16 91Z',dark,5)
  else:
   p('M11 32 27 18 39 23 50 38 40 55 30 70 18 88 12 81 24 63 32 48 31 37 19 40Z',hi,5.4)
   p('M60 38 79 34 87 53 76 61 71 75 63 66 55 73 49 59Z',mid,4.6)
   p('M16 80 49 85 75 80 79 93 48 96 16 91Z',dark,5)
   l('M21 85 43 89',hi,3)
 elif name=='pelvis':
  p('M13 15 81 8 95 59 74 90 56 74 38 96 27 78 8 82Z',body,8)
  p('M12 17 82 9 88 30 48 42 12 33Z',dark,5.5)
 elif name.startswith('upper_arm'):
  a='M28 10 56 3 82 13 93 29 81 50 58 62 74 87 57 97 33 95 19 69 8 48 18 24Z' if L else 'M20 6 50 3 72 17 84 39 76 52 94 79 71 96 47 98 34 86 44 62 19 49 10 27Z'
  p(a,SKIN,8.5)
  if L:
   p('M28 10 56 3 82 13 93 29 81 48 65 39 50 57 38 43 17 52 8 48 18 24Z',body,8)
   fill('M30 14 56 8 79 17 67 28 45 26 19 43Z',mid);l('M20 28 46 15 M17 38 45 25 M18 46 35 36',SCR,3.8)
   fill('M26 64 42 55 49 77 43 90 34 89Z',SHADE)
  else:
   p('M20 6 50 3 72 17 84 39 76 52 63 42 48 55 33 44 19 49 10 27Z',body,8)
   fill('M23 11 47 8 67 20 73 33 47 24 24 37Z',mid)
   fill('M49 58 59 53 70 75 56 90 48 87Z',SHADE)
 elif name.startswith('forearm'):
  a='M34 5 91 18 56 51 70 86 46 97 18 90 7 53Z' if L else 'M11 18 68 5 75 37 94 61 78 91 45 98 17 87 26 57Z'
  p(a,SKIN,8.5);fill('M35 12 66 20 42 51 53 84 43 90 27 85 17 53Z' if L else 'M19 23 45 16 52 38 41 59 35 89 26 84 36 57Z',SHADE)
  if kind=='swamp':
   p('M26 51 62 45 75 66 32 73Z',shadow,5);l('M32 55 63 51',hi,3)
 elif name.startswith('hand'):
  a='M39 7 73 16 65 36 88 51 94 72 78 82 70 66 72 93 56 97 48 84 41 94 26 87 20 68 9 72 5 51 19 30Z' if L else 'M30 14 62 6 78 31 83 46 96 65 87 82 74 75 68 93 51 97 45 79 32 94 16 83 24 64 6 67 10 45Z'
  p(a,SKIN,8)
  fill('M31 22 47 15 37 51 23 66 15 57Z' if L else 'M29 22 51 13 44 39 31 57 20 65 15 47Z',SHADE)
  l('M39 67 42 88 M57 64 60 90 M76 61 80 79' if L else 'M28 62 22 80 M49 64 45 89 M70 59 67 87',INK,5.3)
 elif name.startswith('thigh'):
  a='M12 20 72 6 90 25 83 55 68 59 73 85 55 97 29 89 18 65 11 47Z' if L else 'M24 7 82 21 90 43 77 58 85 83 65 98 41 92 26 72 16 49Z'
  p(a,SKIN,8.4)
  p('M12 20 72 6 90 25 83 55 69 49 58 67 41 55 24 65 11 47Z' if L else 'M24 7 82 21 90 43 77 58 64 51 49 67 32 53 16 49Z',body,7.8)
  fill('M21 24 39 20 35 50 22 56Z',shadow)
  if kind!='swamp':l('M19 31 62 19',hi,3)
 elif name.startswith('shin'):
  a='M16 18 72 6 88 29 76 84 59 97 28 91 12 77Z' if L else 'M24 6 79 23 88 64 75 89 39 97 18 79 11 42Z'
  p(a,SKIN,8);p('M16 18 72 6 88 29 76 51 65 43 50 57 38 44 21 57 12 39Z' if L else 'M24 6 79 23 88 48 73 57 59 43 43 59 26 49 11 39Z',body,7.5)
  fill('M22 62 36 68 32 89 21 82Z',SHADE)
  if kind=='swamp':p('M15 75 71 63 78 84 61 96 28 91 12 79Z',shadow,4.8)
 elif name.startswith('foot'):
  p('M13 7 58 5 58 35 92 48 95 74 66 94 8 79 5 50Z',dark,7.8)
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
 for kind in ('jungle','rice_paddy','swamp','rocks'):
  atlas=Image.new('RGBA',source.size);regions={}
  for d,parts in DATA['directions'].items():
   for name,info in parts.items():
    r=tuple(info['independent_rect'])
    if r not in regions:regions[r]=(name,(r[2],r[3]),kind,int(d))
  with ThreadPoolExecutor(max_workers=4) as pool:
   for r,im in zip(regions,pool.map(lambda args:draw(*args),regions.values())):
    assert im.getbbox();atlas.paste(im,(r[0],r[1]))
  atlas.save(outdir/f'screamer_{kind}.webp',lossless=True,quality=95,method=5,exact=True)
  print(kind,len(regions),flush=True)
if __name__=='__main__':generate()
