"""Native vector forest continuation around the author's original camp.
Every canopy and leaf is unique, with no rectangular edge or stamp.
The original playfield, paths and all navigation coordinates are preserved.
"""
from pathlib import Path
import math,random
R=Path(__file__).resolve().parents[1];r=random.Random(437)
W,H=1440,1040;X,Y=-368,-248
palette=['#36472c','#465631','#58683a','#657743','#728447','#52643a','#3e502e']
line='#27321e'
def polygon(pts,fill,stroke=line,sw=1.6):
 return '<polygon points="'+' '.join(f'{x:.2f},{y:.2f}' for x,y in pts)+f'" fill="{fill}" stroke="{stroke}" stroke-width="{sw}" stroke-linejoin="round"/>'
def ring(x,y,radius,n,stretch=1):
 return [(x+math.cos(a:=i*math.tau/n)*radius*r.uniform(.76,1.05),y+math.sin(a)*radius*stretch*r.uniform(.79,1.04)) for i in range(n)]
def shade(rgb,k):
 vals=[max(0,min(255,round(int(rgb[i:i+2],16)*k))) for i in [1,3,5]];return '#'+''.join(f'{x:02x}' for x in vals)
def leaf(cx,cy,a,n,base,sh=1.0):
 v=(math.cos(a),math.sin(a));q=(-v[1],v[0]);f=lambda t,u:(cx+v[0]*n*t+q[0]*n*u,cy+v[1]*n*t+q[1]*n*u)
 p=[f(0,0),f(.22,-.13),f(.45,-.20),f(.62,-.13),f(.79,-.08),f(1,0),f(.78,.12),f(.62,.16),f(.38,.20),f(.18,.12)]
 return polygon(p,base,line,1.5)+polygon([f(0,0),f(.48,-.01),f(1,0),f(.60,.065),f(.25,.10)],shade(base,.80),'none',0)+f'<path d="M {f(.12,0)[0]:.1f} {f(.12,0)[1]:.1f} Q {f(.48,-.005)[0]:.1f} {f(.48,-.005)[1]:.1f} {f(.89,0)[0]:.1f} {f(.89,0)[1]:.1f}" fill="none" stroke="{shade(base,1.31)}" stroke-width="1.25"/>'
def canopy(x,y,radius,base):
 # Tropical fan leaves, long curved fronds and broadleaf clusters. No
 # repeated pebble-like crowns or hard global edge. Each fan is unique.
 out=''
 shape=r.random()
 if shape<.43:
  n=r.randint(7,11);a0=r.uniform(0,math.tau)
  for i in range(n):
   a=a0+i*math.tau/n+r.uniform(-.24,.24);out+=leaf(x+r.uniform(-5,5),y+r.uniform(-6,6),a,radius*r.uniform(.58,1.25),shade(base,r.uniform(.79,1.22)))
 elif shape<.78:
  n=r.randint(5,8);a0=r.uniform(0,math.tau)
  for i in range(n):
   a=a0+i*math.tau/n+r.uniform(-.22,.22);rr=radius*r.uniform(.7,1.16);u=(math.cos(a),math.sin(a));v=(-u[1],u[0]);f=lambda t,z:(x+u[0]*rr*t+v[0]*rr*z,y+u[1]*rr*t+v[1]*rr*z)
   pts=[f(0,0),f(.22,-.04),f(.38,-.24),f(.68,-.28),f(.86,-.18),f(1,0),f(.83,.24),f(.62,.27),f(.38,.17),f(.18,.05)]
   out+=polygon(pts,shade(base,r.uniform(.85,1.14)),line,1.25)+polygon([f(0,0),f(.51,.02),f(1,0),f(.77,.21),f(.37,.14)],shade(base,.80),'none',0)
   out+=polygon([f(.08,0),f(.65,-.035),f(.90,0),f(.63,.02)],shade(base,1.17),'none',0)
 else:
  # Fern with alternating small pinnae on several longer fronds.
  for a in [r.uniform(-.3,.3)+i*math.tau/6 for i in range(6)]:
   rr=radius*r.uniform(.85,1.24);u=(math.cos(a),math.sin(a))
   for j in range(1,6):
    z=j/6;xx=x+u[0]*rr*z;yy=y+u[1]*rr*z
    for sign in (-1,1):out+=leaf(xx,yy,a+sign*(.80+.20*z),rr*.40*(1-.64*z),shade(base,r.uniform(.84,1.17)))
 return out
# Full perimeter, clear center. Ground stays unchanged. Outer layers are low
# contrast; near the original painted canopy their palette matches its greens.
body='<g><rect x="-368" y="-248" width="1440" height="1040" fill="#34442a"/>'
# Background broad leaf crowns, nonperiodic placements. Keep spatial depth.
for row in range(-4,14):
 for col in range(-6,18):
  x=col*68+r.uniform(-33,33);y=row*66+r.uniform(-30,30)
  if 24<x<680 and 25<y<518:continue
  dist=max(0,-x,x-704,-y,y-544);base=r.choice(palette[:4]);base=shade(base,1-min(.25,dist*.0011));body+=canopy(x,y,r.uniform(40,76),base)
# Seam ring: individually placed richer foliage at playfield edges, not a row
# of tree stickers. Mostly broad crowns, little contrast, no road obstruction.
for side in ('left','right','top','bottom'):
 n=13 if side in ('left','right') else 16
 for i in range(n):
  if side=='left':x=r.uniform(-20,25);y=i*45+r.uniform(-18,18)
  elif side=='right':x=r.uniform(679,727);y=i*45+r.uniform(-16,16)
  elif side=='top':x=i*46+r.uniform(-14,14);y=r.uniform(-20,18)
  else:
   x=i*46+r.uniform(-14,14);y=r.uniform(525,565)
   if 290<x<418:continue
  if side=='bottom' and 290<x<418:continue
  body+=canopy(x,y,r.uniform(29,48),r.choice(palette[1:5]))
body+='</g>'
svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="{X} {Y} {W} {H}">{body}</svg>'
(R/'assets/lobby/decor/forest_perimeter.svg').write_text(svg)
