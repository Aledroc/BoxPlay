"""Native faceted reference-style gameplay effects, no gameplay or audio generated.
Keep resource dimensions/registration points while redrawing all projectile,
flash, smoke, explosion, impact, blood and scorch artwork."""
from pathlib import Path
import math,random,io,gzip
from PIL import Image
import cairosvg
R=Path(__file__).resolve().parents[1];A=R/'assets';V=R/'art_source/vector';INK='#171b12';CREAM='#ffe6a5'
def P(d,f,s=INK,w=2):return f'<path d="{d}" fill="{f}" stroke="{s}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def ell(x,y,rx,ry,c,op=1):return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{c}" opacity="{op}"/>'
def poly(points,f,stroke=INK,w=2,opacity=1):return f'<polygon points="'+" ".join(f'{x:.2f},{y:.2f}' for x,y in points)+f'" fill="{f}" stroke="{stroke}" stroke-width="{w}" opacity="{opacity}" stroke-linejoin="round"/>'
def svg(w,h,inner,scale=1):return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w*scale}" height="{h*scale}" viewBox="0 0 {w} {h}">{inner}</svg>'
def save(rel,w,h,body,native=False):
 p=A/rel;original=Image.open(p).size;body_svg=svg(w,h,body);master=V/(rel+'.svgz');master.parent.mkdir(exist_ok=True,parents=True)
 with gzip.open(master,'wt') as f:f.write(body_svg)
 im=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=body_svg.encode(),output_width=original[0],output_height=original[1]))).convert('RGBA');im.quantize(colors=256,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE).save(p,optimize=True)
 if native:(p.with_suffix('.svg')).write_text(svg(w,h,body,2))

bullet=P('M10 15 43 12 57 16 43 20 10 18Z','#ac813b',INK,2)+P('M24 13 43 12 57 16 43 17 24 16Z',CREAM,INK,1)+P('M4 16 24 15 24 18 2 19Z','#f4be56','none',0)+P('M44 13 55 16 44 19Z','#f9dec0','none',0)
grenade=P('M17 7 28 7 29 15 35 18 41 28 37 39 25 44 12 39 7 27 12 17 17 14Z','#687348',INK,3)+P('M12 17 24 14 35 18 28 25 13 23Z','#9a9f6b',INK,2)+P('M28 25 35 18 41 28 37 39 28 41Z','#444b30',INK,2)+P('M16 7 28 7 30 12 17 14Z','#343a2c',INK,2)+P('M18 28 21 25 M12 35 19 30 M14 39 21 34','none','#d5ca95',2)
rocket=P('M10 13 50 11 67 18 50 25 10 23Z','#72794b',INK,2.4)+P('M12 13 50 11 67 18 51 18 12 17Z','#b6ad74',INK,1.8)+P('M48 13 60 14 67 18 59 22 48 24Z','#d4cda0',INK,1.6)+P('M14 13 9 5 5 6 8 18 5 29 10 30 15 23Z','#454d35',INK,2)+P('M5 15 0 18 5 21 12 18Z','#f2a136','none',0)+P('M4 17 11 17 11 19 3 19Z',CREAM,'none',0)
fire=P('M3 23 10 17 5 5 17 11 24 2 28 8 38 14 36 22 38 31 30 39 18 40 7 34Z','#af3d20','#501f14',2.4)+P('M8 24 15 16 16 9 24 16 29 7 33 19 34 29 25 36 13 34Z','#f18b31','#a8481c',2)+P('M15 27 22 17 27 23 29 30 22 33Z','#ffe4a0','#f4bb66',1.2)
for rel,w,h,body,native in [
 ('sprites/weapons/bullet_projectile.png',64,32,bullet,True),('sprites/weapons/grenade_projectile.png',48,48,grenade,True),('sprites/weapons/rocket_projectile.png',72,36,rocket,True),('sprites/weapons/fireball.png',39,42,fire,True),('effects/fireball.png',39,42,fire,False),('sprites/weapons/grenade.png',48,48,grenade,False),('sprites/weapons/rocket.png',72,36,rocket,False)]:save(rel,w,h,body,native)
# Unique muzzle geometry, all oriented from the real muzzle toward +X.
for typ in ['pistol','shotgun','uzi','railgun']:
 if typ=='railgun':
  b=P('M20 35 38 24 49 30 81 35 48 40 37 48Z','#77b0e1','#334d70',2)+P('M28 35 44 32 73 35 44 38Z','#e7f2ef','none',0)+P('M35 17 39 29 M35 53 39 41','none','#a9e3ef',2)
 else:
  broad=typ=='shotgun';long=typ=='uzi';span=77 if broad else 69 if long else 61;upper=4 if broad else 12;lower=66 if broad else 59
  b=P(f'M20 35 32 24 28 {upper} 48 26 {span} 35 49 43 28 {lower} 33 46Z','#f18b32','#a44f22',2)+P(f'M25 35 35 28 48 30 {span-6} 35 48 40 35 42Z','#fff0ad','none',0)+P('M31 17 29 11 M33 52 31 59','none','#efad53',2)+P(f'M{span-5} 24 l8 -3 M{span-5} 46 l7 3','none','#f7c778',1.4)
 save('effects/muzzle_flash_'+typ+'.png',86,70,b)
# Directional streak, ground splats, impact and char marks.
save('effects/bullet_hit.png',23,34,P('M11 1 14 12 22 8 18 18 22 26 13 24 11 33 7 23 1 25 5 17 1 10 9 13Z','#d9a14b','#493724',1.2)+P('M11 10 14 17 11 23 8 16Z',CREAM,'none',0))
save('effects/wall_mark.png',29,24,P('M2 9 10 3 20 4 27 11 20 20 9 22 2 16Z','#40372a','#24271b',1.3)+P('M9 10 15 6 21 12 15 18 8 15Z','#24271c',INK,1)+P('M4 6 1 2 M24 7 28 4 M7 21 3 23','none','#aa976c',1.5))
save('effects/blood_hit_back.png',75,8,P('M0 4 13 1 24 3 39 0 52 3 74 4 50 5 40 8 25 6 12 7Z','#681d1d','none',0)+P('M14 3 29 3 40 2 53 4 32 5 18 5Z','#b53c32','none',0))
for rel,wh in [('effects/blood_splat.png',(69,66)),('effects/blood_pool.png',(61,55))]:
 w,h=wh;r=random.Random(67);pts=[]
 for i in range(24):
  ang=i*math.tau/24;rad=r.uniform(.31,.48);pts.append((w*.5+math.cos(ang)*w*rad,h*.5+math.sin(ang)*h*rad))
 b=poly(pts,'#6d2020','#411718',1.5,.9)+poly([(w*.5+math.cos(i*math.tau/15)*w*.26,h*.5+math.sin(i*math.tau/15)*h*.24) for i in range(15)],'#982c29','none',0,.82)
 for i in range(8):
  ang=r.random()*math.tau;rad=r.uniform(.32,.44);x=w*.5+math.cos(ang)*w*rad;y=h*.5+math.sin(ang)*h*rad;b+=poly([(x-2,y),(x,y-1.7),(x+2.7,y+.4),(x,y+1.6)],'#661e20','none',0,.8)
 save(rel,w,h,b)
w=h=122;r=random.Random(13);pts=[(61+math.cos(i*math.tau/24)*r.uniform(43,59),61+math.sin(i*math.tau/24)*r.uniform(43,59)) for i in range(24)];b=poly(pts,'#242218','none',0,.55)+poly([(61+math.cos(i*math.tau/20)*r.uniform(28,42),61+math.sin(i*math.tau/20)*r.uniform(28,42)) for i in range(20)],'#171810','none',0,.61)
for i in range(12):
 ang=r.random()*math.tau;rad=r.uniform(12,48);xx=61+math.cos(ang)*rad;yy=61+math.sin(ang)*rad;b+=P(f'M{xx:.1f} {yy:.1f} l{r.uniform(-7,7):.1f} {r.uniform(-5,5):.1f}','none','#66533a',1.9)
save('effects/scorch_mark.png',122,122,b)
# Angular layered smoke: no repeating bright glossy circles.
def smoke(w,h,progress,seed):
 r=random.Random(seed);body='';base=w*(.12+progress*.21);colors=['#626352','#7d7966','#4b4d40','#a49a7e']
 for i in range(7):
  a=i*math.tau/7;cx=w*.5+math.cos(a)*base*.7;cy=h*.50+math.sin(a)*base*.65;rr=base*r.uniform(.65,1.05);pts=[(cx+math.cos(j*math.tau/9)*rr*r.uniform(.82,1.05),cy+math.sin(j*math.tau/9)*rr*r.uniform(.8,1.05)) for j in range(9)];body+=poly(pts,colors[i%4],'none',0,(1-progress*.7)*.78)
 return body
save('effects/smoke_cloud.png',134,134,smoke(134,134,.42,4))
for i in range(1,7):save(f'effects/rocket_smoke/{i:02}.png',128,128,smoke(128,128,(i-1)/5,17))
# 18 native frames for ground/midair explosions: a hot jagged cloud expands,
# its faces darken into smoke, embers drift and fade. Same registration box.
for mid in (False,True):
 folder='explosion_midair' if mid else 'explosion';w=217;h=217 if mid else 163;cx=108;cy=108
 for i in range(1,19):
  t=(i-1)/17;r=random.Random(101 if mid else 83);body='';rad=18+70*(1-math.exp(-t*5));heat=max(0,1-t*1.6)
  for k in range(9):
   a=k*math.tau/9;ox=cx+math.cos(a)*rad*.47;oy=cy+math.sin(a)*rad*.37-(0 if mid else 12*(1-t));rr=rad*r.uniform(.42,.82);pts=[(ox+math.cos(j*math.tau/8)*rr*r.uniform(.76,1.13),oy+math.sin(j*math.tau/8)*rr*r.uniform(.70,1.07)) for j in range(8)]
   color=('#b34b21' if k%2 else '#ee8832') if t<.34 else ['#747060','#635f50','#46463b'][k%3]
   body+=poly(pts,color,'#6e3824' if heat>.35 else 'none',2 if heat>.35 else 0,max(0,1-t*.86))
  if heat>.02:
   core=rad*(.58+.25*heat);pts=[(cx+math.cos(k*math.tau/18)*core*(1 if k%2==0 else .60),cy+math.sin(k*math.tau/18)*core*(.7 if k%2==0 else .39)-(0 if mid else 9)) for k in range(18)];body+=poly(pts,'#ffd472' if heat<.6 else '#fff1b1','#c56828',2,heat)
   for k in range(8):
    a=k*math.tau/8+0.12;rx=cx+math.cos(a)*rad*1.02;ry=cy+math.sin(a)*rad*.74;body+=P(f'M{rx:.1f} {ry:.1f} l{math.cos(a)*12*heat:.1f} {math.sin(a)*10*heat:.1f}','none','#f5b755',2)
  save(f'effects/{folder}/{i:02}.png',w,h,body)
print('Rebuilt every existing projectile/flash/smoke/explosion/blood/impact/scorch frame as native vector art')
