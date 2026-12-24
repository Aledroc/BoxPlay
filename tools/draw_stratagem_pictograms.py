"""Readable reference-style pictograms for all 27 game stratagems.
Native vector silhouettes only; the established category colors remain.
"""
from pathlib import Path
import gzip,io,math,re
from PIL import Image,ImageDraw
import cairosvg
R=Path(__file__).resolve().parents[1];A=R/'assets/stratagems';M=R/'art_source/vector/stratagems'
INK='#171b15';BONE='#ead9ad';GOLD='#c9a968';DARK='#817451'
def path(d,f=BONE,s=INK,w=3.0):return f'<path d="{d}" fill="{f}" stroke="{s}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
def line(d,c=INK,w=2.2):return path(d,'none',c,w)
def rect(x,y,w,h,f=BONE,s=INK,sw=3):return path(f'M{x} {y} h{w} v{h} h-{w} Z',f,s,sw)
def circle(x,y,r,f=BONE,s=INK,sw=3):return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}" stroke="{s}" stroke-width="{sw}"/>'
def star(cx,cy,r,r2,n=6,f=GOLD):
 return path('M'+' L'.join(f'{cx+math.sin(j*math.pi/n)*(r if j%2==0 else r2):.2f} {cy-math.cos(j*math.pi/n)*(r if j%2==0 else r2):.2f}' for j in range(2*n))+'Z',f)
def arrow(x,y,d='down'):
 b=path(f'M{x-5} {y-16} h10 v13 h8 l-13 13 -13 -13 h8Z',GOLD)
 return b if d=='down' else f'<g transform="rotate(180 {x} {y})">{b}</g>'
def crate(x=33,y=47):
 return path(f'M{x} {y} l30 -15 29 15 -29 15Z',GOLD)+path(f'M{x} {y} l30 15 v29 l-30 -15Z',BONE)+path(f'M{x+30} {y+15} l29 -15 v29 l-29 15Z',DARK)+line(f'M{x+17} {y-7} l29 15 M{x+42} {y+5} v29',INK,2)
def person():return path('M44 21 64 13 83 21 85 48 65 58 45 49Z',BONE)+line('M47 24 65 31 84 23 M65 31 v21',INK,2)+path('M37 67 63 58 90 67 95 92 31 92Z',GOLD)+line('M46 69 47 88 M78 70 82 88',INK,2.0)
def helicopter():return path('M20 59 42 46 79 46 93 57 97 76 81 86 43 84 24 71 8 68 8 62Z',BONE)+path('M54 50 77 50 86 60 81 70 54 70Z','#67847d')+line('M31 88 h54 M39 88 l-4 -9 M78 87 l5 -7 M63 45 v-7 M31 37 h61 M18 61 10 43',INK,3.8)
def aircraft(k):
 if k=='ac47':return path('M17 51 35 48 55 31 65 31 61 48 97 49 105 41 110 42 107 52 114 60 92 65 61 64 58 76 46 78 47 65 20 67Z',BONE)+line('M36 55 h61 M61 55 77 59',DARK,3)+line('M31 75 l-9 13 M42 79 32 93 M53 81 44 95',GOLD,4)
 if k=='b52':return path('M64 12 70 38 116 62 111 71 76 60 73 84 91 94 87 101 64 92 41 101 37 94 55 84 52 60 17 71 12 62 58 38Z',BONE)+line('M64 25 v62 M26 63 52 52 M102 63 76 52',DARK,2.6)+circle(37,78,4,GOLD)+circle(91,78,4,GOLD)
 if k=='napalm_f4':return path('M17 42 54 41 69 22 80 22 76 40 104 45 111 55 104 61 62 61 43 78 32 75 37 61 17 58Z',BONE)+line('M47 48 h52 M66 52 77 55',DARK,2)+flame(64,84,21)
 return path('M64 13 71 36 106 45 108 54 71 51 72 81 86 88 84 95 64 91 44 95 42 88 56 81 57 51 20 54 22 45 57 36Z',BONE)+line('M64 23 v62 M29 49 h23 M76 49 h25',DARK,2.8)+path('M82 97 Q93 86 106 97 Q93 108 82 97Z',GOLD)+circle(94,97,3.5,INK,'none',0)
def flame(x,y,r):return path(f'M{x-r*.9} {y+r*.4} Q{x-r} {y-r*.45} {x-r*.45} {y-r*.75} L{x-r*.34} {y-r*.04} L{x+r*.12} {y-r} Q{x+r*.38} {y-r*.25} {x+r*.82} {y-r*.4} Q{x+r*1.1} {y+r*.3} {x+r*.52} {y+r*.5} Q{x-r*.2} {y+r*.85} {x-r*.9} {y+r*.4}Z',GOLD)+path(f'M{x-r*.25} {y+r*.4} l{r*.3} {-r*.55} {r*.3} {r*.55}Z',BONE,INK,1.8)
def tripod():return path('M50 72 77 72 92 96 81 98 63 83 47 98 35 96Z',GOLD)+rect(55,63,18,14,BONE)
def turret(k):
 b=tripod()
 if k=='turret_m60':return b+path('M23 45 65 43 82 48 106 48 106 57 79 57 69 66 40 63 23 56Z',BONE)+rect(47,60,17,11,GOLD)+line('M30 50 h37 M82 51 h18',DARK,2)
 if k=='turret_m2':return b+path('M19 38 72 37 82 42 109 40 114 48 108 58 79 57 72 64 19 65Z',BONE)+rect(36,52,29,17,GOLD)+line('M26 43 h46 M32 48 h30',DARK,2.2)
 if k=='turret_flamer':return b+path('M20 45 58 45 104 49 104 57 61 61 21 57Z',BONE)+rect(25,60,26,12,GOLD)+flame(100,31,15)
 if k=='turret_mortar':return b+path('M43 69 29 37 39 31 63 59 65 70Z',BONE)+path('M27 33 42 23 48 31 33 41Z',GOLD)+line('M49 29 Q74 8 98 34',GOLD,3.4)+circle(99,35,5,BONE)
 return b+path('M23 35 105 35 109 60 25 65Z',BONE)+path('M27 39 103 39 100 59 31 60Z',DARK)+circle(42,49,6,INK)+circle(65,49,6,INK)+circle(88,49,6,INK)
def radio():return path('M35 41 81 35 95 44 95 92 36 95Z',BONE)+path('M35 41 81 35 95 44 50 50Z',GOLD)+line('M45 42 39 15',INK,4)+rect(47,53,32,14,DARK)+circle(57,80,6,GOLD)+line('M70 73 h15 M70 82 h15',INK,2.4)
def dogtags():return path('M36 28 62 30 72 47 51 91 29 94 20 78Z',BONE)+path('M66 31 85 28 104 42 105 76 91 99 68 95 58 54Z',GOLD)+circle(50,40,4,INK)+circle(83,40,4,INK)+line('M50 36 Q49 9 68 10 Q93 10 84 36',GOLD,3.5)+line('M31 70 45 58 M34 80 49 67 M74 81 92 69',DARK,2.5)
def other(k):
 if k=='extraction':return helicopter()+arrow(64,102,'up')
 if k=='reinforce':return person()+path('M90 26 h10 v12 h12 v10 h-12 v12 h-10 v-12 h-12 v-10 h12Z',GOLD)
 if k=='resupply':return crate()+arrow(64,33)
 if k=='barricade_sandbags':
  b=''
  for y,xs in [(75,[17,48,79]),(51,[32,65])]:
   for x in xs:b+=path(f'M{x} {y} l7 -7 20 0 7 8 -5 16 -24 0Z',BONE)+line(f'M{x+4} {y+9} l23 0',DARK,2.0)
  return b
 if k=='agent_orange':return path('M28 13 C24 31 11 41 12 54 Q15 71 32 69 Q49 65 46 51 Q40 33 28 13Z',GOLD)+path('M50 94 Q50 58 70 52 Q86 42 105 50 Q94 80 62 94Z',BONE)+line('M53 94 93 58 M61 80 60 65 M74 70 85 75',INK,2.7)
 if k=='artillery_105':return path('M15 81 47 40 61 40 67 48 37 88Z',BONE)+circle(36,82,10,GOLD)+line('M59 37 Q79 13 105 41',GOLD,3.5)+star(102,46,16,6)
 if k=='flare':return star(64,44,28,12,8,GOLD)+circle(64,44,7,BONE)+line('M38 77 28 94 M64 81 v20 M90 77 100 94',GOLD,4)
 if k=='flak_m69':return path('M36 22 49 15 64 24 79 15 92 22 100 44 88 55 88 97 40 97 40 55 28 44Z',BONE)+path('M49 15 50 40 78 40 79 15 64 24Z',DARK)+rect(45,55,17,29,GOLD)+rect(67,55,16,29,GOLD)+line('M48 47 h31 M43 91 h43',INK,2.4)
 if k=='furry_mech':return path('M31 28 42 16 87 16 101 32 101 77 88 85 88 103 71 103 71 88 57 88 57 103 40 103 40 85 30 75Z',BONE)+path('M43 32 84 28 91 43 83 64 43 64Z','#668581')+rect(18,44,13,35,GOLD)+rect(101,44,13,35,GOLD)+line('M45 76 h40 M55 39 h24',INK,2.5)
 if k=='jeep_m151':return path('M17 49 41 49 53 24 86 24 99 49 108 58 108 78 17 78Z',BONE)+path('M48 49 57 31 81 31 91 49Z','#668581')+circle(39,81,12,DARK)+circle(89,81,12,DARK)+circle(39,81,5,GOLD)+circle(89,81,5,GOLD)+line('M21 57 h25 M100 58 v13',INK,2.4)
 if k=='flamethrower_m2a1':return path('M22 33 37 24 54 33 54 87 37 95 22 87Z',BONE)+path('M56 33 71 24 88 33 88 87 71 95 56 87Z',GOLD)+line('M22 47 h66 M23 77 h65 M89 57 Q109 62 106 33',INK,3)+flame(106,25,11)
 if k=='m60':return path('M15 54 41 41 77 39 111 43 111 56 82 57 67 66 55 94 41 91 46 65 15 68Z',BONE)+rect(57,62,20,20,GOLD)+line('M27 56 h44 M80 49 h23',DARK,2.6)
 if k=='m67':return path('M17 37 99 37 109 44 109 60 99 69 17 69 12 62 12 43Z',BONE)+path('M21 40 30 40 30 65 21 65Z',GOLD)+path('M84 40 101 42 105 50 100 65 84 65Z',GOLD)+path('M53 70 68 70 63 88 50 88Z',DARK)+line('M40 43 h36 M39 63 h37',DARK,2.4)
 if k=='m79':return path('M13 57 36 44 70 35 112 39 112 58 70 60 51 70 45 89 32 89 37 71 13 74Z',BONE)+path('M18 61 39 53 48 62 31 71 18 70Z',GOLD)+path('M76 37 108 40 108 46 76 45Z',GOLD)
 if k=='prc25':return radio()
 if k=='trophy_dog_tag':return dogtags()
 if k=='trophy_radio_part':return radio()+circle(100,89,10,GOLD)+line('M95 89 h10 M100 84 v10',INK,2.5)
 if k=='trophy_secret_map':return path('M19 37 49 27 79 40 110 26 110 86 80 101 49 88 19 100Z',BONE)+path('M49 27 79 40 80 101 49 88Z',GOLD)+line('M49 33 v52 M79 40 v53 M26 62 40 53 65 71 83 55 98 60',INK,2.8)+circle(98,60,4,GOLD)
 raise KeyError(k)
names=[p.stem for p in A.glob('*.png')]
pal={'general':('#594727','#d0b266'),'equipment':('#284651','#72afca'),'turret':('#35472c','#8eae65'),'strike':('#542e28','#d87763')}
cat={m.group(1):m.group(2) for m in re.finditer(r'"([a-z0-9_]+)": \{\n\s*"id"[^}]+?"category": "([^"]+)"', (R/'scripts/stratagem_data.gd').read_text())}
for k in names:
 bg,accent=pal[cat.get(k,'general')]
 # Open matte field with restrained angled category accents rather than a metallic frame.
 back=path('M10 6 H116 L122 12 V116 L116 122 H10 L6 116 V12Z',bg,INK,5)+path('M12 12 H37 L31 17 H12Z',accent,'none',0)+path('M116 116 H92 L98 111 H116Z',accent,'none',0)+line('M12 21 v90 M116 17 v8',accent,1.8)
 if k.startswith('turret_'):body=turret(k)
 elif k in ['ac47_spooky','b52','napalm_f4','bird_dog']:body=aircraft('ac47' if k=='ac47_spooky' else k)
 else:body=other(k)
 s=f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">{back}<g transform="translate(5 5) scale(.92)">{body}</g></svg>'
 with gzip.open(M/(k+'.png.svgz'),'wt') as f:f.write(s)
 im=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=s.encode()))).convert('RGBA');im.save(A/(k+'.png'),optimize=True)
print(len(names),'distinct category-coded native pictograms')
