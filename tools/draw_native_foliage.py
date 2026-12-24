"""Distinct native foliage and HD prop runtime textures, with old footprint
preserved. Existing map placement and collisions are not modified."""
from pathlib import Path
import gzip,math,random,re
from PIL import Image
R=Path(__file__).resolve().parents[1];A=R/'assets/missions';V=R/'art_source/vector/missions'
INK='#273321';PALETTE=['#596e42','#758547','#8e9b5b','#66784a','#9da86a']
def polygon(pts,base,stroke=INK,sw=1.5):return '<polygon points="'+' '.join(f'{x:.2f},{y:.2f}' for x,y in pts)+f'" fill="{base}" stroke="{stroke}" stroke-width="{sw}" stroke-linejoin="round"/>'
def shade(rgb,k):return '#'+''.join(f'{min(255,max(0,round(int(rgb[i:i+2],16)*k))):02x}' for i in [1,3,5])
def leaf(x,y,angle,n,base,width=.17):
 c=math.cos(angle);s=math.sin(angle);f=lambda t,u:(x+c*n*t-s*n*u,y+s*n*t+c*n*u)
 p=[f(0,0),f(.22,-width*.4),f(.49,-width),f(.67,-width*.74),f(.83,-width*.3),f(1,0),f(.79,width*.68),f(.56,width),f(.27,width*.55)]
 return polygon(p,base)+polygon([f(0,0),f(.46,-width*.07),f(1,0),f(.62,width*.67),f(.23,width*.36)],shade(base,.72),'none',0)+f'<path d="M {f(.12,0)[0]:.1f} {f(.12,0)[1]:.1f} L {f(.86,0)[0]:.1f} {f(.86,0)[1]:.1f}" stroke="{shade(base,1.27)}" stroke-width="1.2"/>'
for i,t in enumerate(['grass_tuft','fern','small_bush','bamboo_clump']):
 r=random.Random(67+i);b=''
 if t=='grass_tuft':
  for j in range(10):
   x=31+r.uniform(-13,15);a=-math.pi*.5+r.uniform(-.90,.90);b+=leaf(x,54+r.uniform(-2,3),a,r.uniform(17,41),r.choice(PALETTE),.07)
 elif t=='fern':
  for j,a in enumerate([-2.7,-2.36,-1.96,-1.57,-1.23,-.81,-.40]):
   rr=r.uniform(26,41);u=(math.cos(a),math.sin(a));x,y=32,51
   b+=f'<path d="M{x} {y} l{u[0]*rr:.1f} {u[1]*rr:.1f}" stroke="#627249" stroke-width="1.8"/>'
   for k in range(1,6):
    z=k/6;yy=y+u[1]*rr*z;xx=x+u[0]*rr*z
    for sign in (-1,1):b+=leaf(xx,yy,a+sign*.99,rr*.32*(1-.38*z),r.choice(PALETTE),.13)
 elif t=='small_bush':
  for j,a in enumerate([-2.8,-2.38,-2.05,-1.70,-1.35,-1.0,-.55,-.25]):b+=leaf(33+r.uniform(-6,6),46+r.uniform(-3,4),a,r.uniform(18,34),r.choice(PALETTE),.27)
  for a in [-2.7,-2.1,-1.5,-.88,-.36]:b+=leaf(34+r.uniform(-8,8),55+r.uniform(-2,2),a,r.uniform(15,27),r.choice(PALETTE),.25)
 else:
  for j in range(6):
   x=19+j*5.5;y1=r.uniform(5,22);x1=x+r.uniform(-9,9)
   b+=polygon([(x-2,56),(x+2,56),(x1+2,y1),(x1-2,y1)],'#77824b',INK,1.1)
   for k in range(3):
    z=.20+k*.24;xx=x+(x1-x)*z;yy=56+(y1-56)*z
    b+=f'<path d="M{xx-2:.1f} {yy:.1f} h4" stroke="#b6c380" stroke-width="1.3"/>'
    b+=leaf(xx,yy,-1.0 if (k+j)%2 else -2.2,r.uniform(9,17),r.choice(PALETTE),.12)
 s=f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 64 64">{b}</svg>';(A/'foliage'/f'{t}.svg').write_text(s)
# Preserve exact original master curves for static mission props and render
# at 2x native density; gameplay scales invert that density.
for sub in ['props','vn_lobby_style']:
 for p in (A/sub).glob('*.png'):
  master=V/sub/(p.name+'.svgz')
  if not master.exists():continue
  s=gzip.open(master,'rt').read();m=re.search(r'<svg[^>]*\bwidth="([0-9.]+)"[^>]*\bheight="([0-9.]+)"[^>]*>',s)
  if not m:continue
  ow,oh=Image.open(p).size;sw,sh=map(float,m.groups());start=f'<svg xmlns="http://www.w3.org/2000/svg" width="{ow*2}" height="{oh*2}" viewBox="0 0 {sw} {sh}">'
  s=s[:m.start()]+start+s[m.end():];p.with_suffix('.svg').write_text(s)
print('Four distinct upright foliage vectors, high-density native mission prop textures')
