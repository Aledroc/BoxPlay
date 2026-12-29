#!/usr/bin/env python3
"""Original eight-view game-only cabin seat illustrations. No vehicle changes."""
from pathlib import Path
import math
R=Path(__file__).resolve().parents[2]
ink='#191d14'
def pt(x,y,z,a):
    c,s=math.cos(a),math.sin(a)
    return 32+(x*c-y*s)*1.6,42+(x*s+y*c)*.72-z*1.6
def poly(ps,fill):
    return '<path d="M'+' L'.join(f'{x:.2f} {y:.2f}' for x,y in ps)+' Z" fill="'+fill+'" stroke="'+ink+'" stroke-width="1.8" stroke-linejoin="round"/>'
def box(a,center,sizes,colors):
    x,y,z=center;d,w,h=sizes;X=[x-d/2,x+d/2];Y=[y-w/2,y+w/2];Z=[z,z+h]
    v={(i,j,k):pt(X[i],Y[j],Z[k],a) for i in range(2) for j in range(2) for k in range(2)}
    faces=[]
    for axis,idx,col in [(0,int(math.sin(a)>=0),colors[1]),(1,int(math.cos(a)>=0),colors[0])]:
        if axis==0:face=[v[idx,j,k] for j,k in [(0,0),(1,0),(1,1),(0,1)]]
        else:face=[v[i,idx,k] for i,k in [(0,0),(1,0),(1,1),(0,1)]]
        faces.append(poly(face,col))
    faces.append(poly([v[0,0,1],v[1,0,1],v[1,1,1],v[0,1,1]],colors[2]))
    return ''.join(faces)
def line(a,points,col,sw=1.5):
    return '<path d="M'+' L'.join(f'{x:.2f} {y:.2f}' for x,y in [pt(*c,a) for c in points])+'" stroke="'+col+'" stroke-width="'+str(sw)+'" stroke-linecap="round" fill="none"/>'
out=[]
for row in range(3):
  for i in range(8):
    a=math.tau*i/8
    if row==0:
      v=box(a,(0,0,0),(17,14,9),('#857a56','#625a43','#b5a178'))
      v+=line(a,[(-7,0,9.3),(7,0,9.3)],'#dace9e',3.3)+line(a,[(0,-5,9.4),(0,5,9.4)],'#dace9e',3.3)
      v+=line(a,[(-6,-5,9.5),(6,-5,9.5)],'#424b36')
    else:
      coat=('#b99863','#765638','#d1b680') if row==1 else ('#81804b','#4a4b30','#a7a267')
      skin=('#e4ae75','#a5714d','#ffce8b') if row==1 else ('#c08a57','#865537','#dfb577')
      hair=('#60432f','#3c2c20','#806045') if row==1 else ('#403429','#2d251e','#675245')
      v=''
      for side in sorted([-1,1],key=lambda q:q*math.cos(a)):
        v+=box(a,(6,side*3.1,-4),(10,5,5),('#514536','#322b25','#76634a'))
        v+=box(a,(10,side*3.1,-8),(5,5,5),('#3e382c','#27251f','#655943'))
      v+=box(a,(-1,0,0),(7,12,10),coat)
      for side in sorted([-1,1],key=lambda q:q*math.cos(a)):
        v+=box(a,(2,side*7.0,1),(7,3.8,7),coat)
        v+=box(a,(6,side*5.7,1),(4,3.8,3),skin)
      v+=box(a,(0,0,10),(10.2,11,12.2),skin)
      v+=box(a,(-1.3,0,20),(11,11.8,3.7),hair)
      if math.sin(a)>.12:
        for y in [-2.7,2.7]:
          v+=line(a,[(5.35,y,17),(5.35,y,15.2)],ink,1.8)
        v+=line(a,[(5.35,-1.7,12.9),(5.35,1.7,12.9)],ink,1.3)
      else:
        v+=line(a,[(-5.3,-4.2,19),(-5.3,3.9,19)],hair[1],1.7)
      if row==2:v+=line(a,[(5.45,-4.6,19),(5.45,4.6,19)],'#ead7ab',2.4)
    out.append(f'<g transform="translate({i*64} {row*64})">{v}</g>')
(R/'assets/vehicles/medical_seat_views.svg').write_text('<svg xmlns="http://www.w3.org/2000/svg" width="512" height="192" viewBox="0 0 512 192">'+''.join(out)+'</svg>\n')
