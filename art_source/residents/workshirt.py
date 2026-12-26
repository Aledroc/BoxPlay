#!/usr/bin/env python3
"""Original civilian clothing study, based on the user's own approved modular anatomy.
No reference images copied or generated; all visible clothing/head is freshly drawn as facets.
Native hand / bare forearm art remains on the original approved rig.
"""
from pathlib import Path
import math,json
R=Path(__file__).resolve().parents[2]
source=json.loads((R/'assets/characters/skeletons/index.json').read_text())['skins']['zombie']['directions']
ink='#11120e';hair='#372f26';hairdark='#29271f';hairmid='#503d29';hairlight='#83613e'
skin='#b4b198';skinshade='#757761';skinlite='#c3bea1'
shirt='#626d57';shirtmid='#78816a';shirtlite='#a3a585';shirtdark='#414a3b'
cloth='#37382d';clothlite='#62604a';clothdark='#25271f';shoe='#24241f';shoelite='#4c473a';ivory='#edddb5'
straw='#a89760';strawshade='#796e46';strawlite='#d9c696';strawdark='#564b31'
def poly(p,fill,stroke=0,col=ink):
 return '<path d="M'+' L'.join(f'{x:.2f} {y:.2f}' for x,y in p)+'Z" fill="'+fill+'"'+(f' stroke="{col}" stroke-width="{stroke}" stroke-linejoin="round" stroke-linecap="round"' if stroke else '')+'/>'
def line(p,w,col):
 return '<path d="M'+' L'.join(f'{x:.2f} {y:.2f}' for x,y in p)+f'" fill="none" stroke="{col}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def blend(p,q,t):return (p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t)
def interp(face,u,v):return blend(blend(face[0],face[1],u),blend(face[3],face[2],u),v)
def on(face,pts,fill,st=0,col=ink):return poly([interp(face,x,y) for x,y in pts],fill,st,col)
def on_line(face,pts,w,col):return line([interp(face,x,y) for x,y in pts],w,col)
def mirror(pts,flipped):return [(100-x,y) for x,y in pts] if flipped else pts

def head(d):
 # The field hat is a shallow faceted woven cone. Its lower edge sits
 # above the original small infected face; rear/side planes are occluded
 # by the brim, not front faces copied to the back.
 rear=d in (5,6,7)
 flip=d in (3,4,7)
 axial=d in (2,6)
 diag=d in (1,3,5,7)
 def P(pts,c,w=0):return poly(mirror(pts,flip),c,w)
 def L(pts,w,c):return line(mirror(pts,flip),w,c)
 if axial:
  chin=[(24,56),(77,56),(82,84),(66,96),(35,96),(18,84)]
  out=[(5,58),(14,45),(40,12),(50,6),(60,12),(86,45),(95,58),(96,66),(79,78),(49,81),(21,77),(4,66)]
  a=P(chin,hairdark,6.8)
  a+=P([(23,64),(77,64),(77,83),(66,94),(35,94),(23,83)],skin if not rear else hairmid,3.8)
  if not rear:
   a+=P([(32,72),(44,72),(44,84),(32,84)],ink)
   a+=P([(57,72),(69,72),(69,84),(57,84)],ink)
  else:a+=P([(25,80),(36,88),(66,88),(77,80),(77,85),(66,94),(35,94),(23,84)],skinshade)
  face_art=a;a=""
  a+=P(out,strawdark,7.3)
  a+=P([(6,59),(16,44),(40,12),(50,6),(53,44),(30,62)],strawlite)
  a+=P([(50,6),(60,12),(86,44),(94,59),(68,63),(53,44)],strawshade)
  a+=P([(53,44),(68,63),(49,70),(30,62)],straw)
  a+=P([(6,59),(30,62),(49,70),(68,63),(94,59),(94,66),(79,75),(49,79),(21,75),(6,66)],straw,4.6)
  a+=L([(16,50),(24,38),(33,29)],3.8,ivory)
  a+=L([(24,54),(37,38)],2.8,ivory)
  return face_art+'<g transform="translate(0 1.2) scale(1 .865)">'+a+'</g>'
 # Low three-quarter profile: separate near crown, back crown, front
 # band and visible jaw. A broad top plane and angled brim read at 32px.
 jaw=[(28,53),(71,51),(81,66),(80,83),(63,96),(41,91),(22,83)]
 side=[(25,60),(48,66),(48,92),(39,90),(24,82)]
 front=[(48,66),(80,59),(80,82),(63,96),(48,92)]
 a=P(jaw,hairdark,7.2)
 a+=P(side,skinshade if not rear else hairmid,3.7)
 a+=P(front,skinlite if not rear else hairmid,3.9)
 if not rear:
  # Lower face inherits native stone-like angular cheek and square eye.
  a+=P([(49,70),(59,67),(59,80),(49,83)],ink)
  if diag:a+=P([(66,65),(75,62),(75,74),(66,77)],ink)
  a+=P([(26,65),(35,68),(35,83),(26,79)],hairdark)
 else:
  a+=P([(25,81),(39,90),(48,92),(63,96),(80,83),(80,87),(63,98),(41,94),(23,86)],skinshade)
  a+=P([(31,64),(47,70),(47,90),(36,87)],hair)
 apex=(42,6) if diag else (38,8)
 brim=[(6,54),(17,39),(apex[0]-7,13),apex,(apex[0]+12,13),(88,43),(95,56),(95,64),(70,74),(38,76),(7,63)]
 face_art=a;a=""
 a+=P(brim,strawdark,7.4)
 a+=P([(7,54),(17,39),(apex[0]-7,13),apex,(47,35),(38,60),(22,59)],strawlite)
 a+=P([apex,(apex[0]+12,13),(88,43),(94,56),(70,64),(47,35)],strawshade)
 a+=P([(47,35),(70,64),(38,66),(38,60)],straw)
 a+=P([(7,54),(22,59),(38,66),(70,64),(94,56),(94,63),(70,73),(38,75),(7,62)],straw,4.6)
 a+=L([(14,49),(26,36),(33,28)],4.0,ivory)
 a+=L([(23,53),(39,38)],3.8,ivory)
 a+=L([(34,55),(45,45)],3.6,ivory)
 # Only sparse, subdued woven grooves, not a noisy radial diagram.
 a+=L([(59,37),(72,48),(83,52)],2.1,strawdark)
 return face_art+'<g transform="translate(0 1.2) scale(1 .865)">'+a+'</g>'

def shirtbody(d):
 # One large worn cotton front and one shaded flank; no armoured
 # shoulder segments. The lower edge follows the modular native hips.
 axial=d in (2,6);rear=d in (5,6,7)
 if axial:
  f=[(13,25),(87,25),(87,96),(13,96)];faces=[(f,'back' if rear else 'front',shirt)]
  outline=[(4,23),(24,6),(76,6),(96,23),(93,43),(89,86),(86,97),(72,90),(62,97),(51,93),(35,98),(26,92),(13,97),(10,45)]
  shoulder=[(4,23),(24,6),(76,6),(96,23),(78,29),(25,29)]
 else:
  flip=d in (3,4,7)
  seam=57 if d in (0,3,5) else 39
  l=[(7,25),(seam,36),(seam,96),(8,86)]
  r=[(seam,36),(93,22),(92,87),(seam,96)]
  outline=[(4,24),(20,6),(59,4),(86,13),(96,27),(92,44),(95,88),(84,97),(72,92),(62,97),(seam,92),(42,98),(31,91),(17,95),(7,87),(8,47)]
  shoulder=[(4,24),(20,6),(59,4),(86,13),(96,27),(seam,36)]
  if d in (0,1):kindl,kindr='side','front'
  elif d in (3,4):kindl,kindr='front','side'
  elif d==5:kindl,kindr='back','side'
  else:kindl,kindr='side','back'
  faces=[(l,kindl,shirtmid),(r,kindr,shirt)]
 a=poly(outline,shirtdark,7.4)
 for f,k,c in faces:
  a+=poly(f,c,4.6)
  # Broad, dark lower cloth plane, no cluttered tessellation.
  a+=on(f,[(.03,.83),(.26,.70),(.46,.79),(.62,.73),(.93,.68),(1,1),(0,1)],shirtdark)
  if k=='front':
   a+=on_line(f,[(.47,.05),(.48,.47),(.44,.91)],4.1,ink)
   a+=on(f,[(.63,.32),(.91,.31),(.91,.56),(.65,.59)],shirtdark,2.1)
   a+=on(f,[(.67,.36),(.86,.35),(.86,.52),(.68,.55)],shirtmid)
   a+=on(f,[(.12,.68),(.29,.64),(.33,.86),(.15,.90)],clothlite,2.2)
   a+=on_line(f,[(.16,.71),(.26,.68)],2.1,ivory)
  elif k=='back':
   a+=on_line(f,[(.12,.17),(.46,.23),(.86,.15)],3.4,ink)
   a+=on_line(f,[(.49,.47),(.46,.72),(.37,.84)],3.3,shirtdark)
  else:
   if f is faces[0][0]:
    for v in (.23,.36,.49):a+=on_line(f,[(.10,v+.12),(.42,v)],3.7,ivory)
   else:a+=on_line(f,[(.48,.53),(.54,.78)],3.0,shirtdark)
 a+=poly(shoulder,shirtmid,4.2)
 sx=50 if axial else seam
 a+=poly([(sx-24,9),(sx-4,5),(sx+1,19),(sx-10,32),(sx-26,22)],shirtlite,3.3)
 a+=poly([(sx+4,5),(sx+26,11),(sx+28,23),(sx+11,34),(sx,19)],shirt,3.3)
 a+=line([(sx-19,10),(sx-8,7)],3.5,ivory)
 if axial:a+=line([(13,94),(26,88),(35,96),(51,89),(62,96),(72,88),(85,94)],4.3,ink)
 else:a+=line([(9,86),(17,92),(31,88),(42,96),(seam,89),(62,96),(72,89),(84,95),(94,87)],4.3,ink)
 return a

def sleeve(d,p):
 # Short rough shirt sleeve, bare native infected arm below; simple
 # shoulder/side faces and a torn hem instead of a separate epaulet.
 left=p.endswith('left')
 o=[(20,8),(67,3),(94,15),(87,43),(72,56),(72,89),(46,97),(15,83),(8,53),(9,27)]
 a=poly(o,skinshade,10.5)
 a+=poly([(13,34),(48,26),(76,32),(71,81),(46,97),(15,83),(9,53)],skin)
 a+=poly([(20,8),(67,3),(94,15),(87,43),(68,55),(44,46),(26,55),(9,42)],shirt,5.3)
 a+=poly([(20,8),(67,3),(91,15),(57,24),(20,26)],shirtmid,1.8)
 a+=line([(24,11),(49,6),(63,7)],3.3,shirtlite)
 if left:
  for y in (22,34,46):a+=line([(17,y+7),(38,y)],4.2,ivory)
 a+=poly([(13,56),(35,59),(28,81),(19,84)],skinshade)
 return a

def pelvis():
 a=poly([(8,17),(84,7),(96,30),(88,93),(64,87),(39,97),(10,87)],clothdark,10.3)
 a+=poly([(8,17),(59,9),(91,20),(93,35),(39,43),(9,34)],clothlite,4.5)
 a+=poly([(11,36),(49,42),(48,85),(26,91),(10,87)],cloth)
 a+=line([(48,42),(49,80),(61,88)],4.7,ink)
 return a

def thigh(p):
 a=poly([(12,5),(79,3),(95,18),(85,79),(76,94),(63,86),(49,98),(31,89),(14,96),(5,76)],clothdark,12.0)
 a+=poly([(12,7),(79,3),(90,13),(31,29),(6,24)],clothlite,4.3)
 a+=poly([(12,25),(35,31),(90,18),(83,71),(65,86),(49,91),(32,81),(14,91)],cloth)
 a+=line([(15,30),(87,20)],5.2,ink)
 if p.endswith('left'):
  a+=line([(16,49),(32,41)],4.0,ivory)
  a+=line([(14,64),(29,56)],4.0,ivory)
 return a

def shin(p):
 a=poly([(15,6),(74,3),(94,14),(86,64),(78,95),(44,98),(11,82),(7,45)],skinshade,11.0)
 a+=poly([(15,6),(74,3),(94,14),(86,56),(66,66),(49,51),(30,65),(11,56),(7,45)],cloth,5.1)
 a+=poly([(15,6),(74,3),(87,15),(40,26),(10,21)],clothlite,3.4)
 a+=poly([(14,61),(27,65),(44,54),(63,69),(83,66),(78,91),(44,96),(13,82)],skin)
 return a

def slipper(direction):
 # Full cuboid work shoes with a thick sole, light toe top and side plane.
 axial=direction in (2,6);flip=direction in (3,4,5)
 def P(pts,c,w=0):return poly(mirror(pts,flip),c,w)
 def L(pts,w,c):return line(mirror(pts,flip),w,c)
 if axial:
  a=P([(10,4),(88,4),(91,43),(96,52),(96,93),(4,93),(4,52),(10,43)],shoe,12)
  a+=P([(10,5),(88,5),(88,27),(10,27)],shoelite,4.6)
  a+=P([(10,43),(88,43),(95,59),(5,59)],ivory,4.8)
  a+=P([(6,60),(94,60),(94,91),(6,91)],shoe,4.2)
  if direction==2:
   for x in (12,24):a+=L([(x,88),(x+18,66)],5.6,ivory)
  return a
 a=P([(7,7),(49,4),(69,17),(69,35),(95,48),(95,83),(58,97),(7,80)],shoe,11.4)
 a+=P([(7,7),(49,4),(69,17),(28,24),(7,19)],shoelite,4.3)
 a+=P([(7,41),(28,35),(69,30),(95,48),(57,63)],ivory,4.3)
 a+=P([(7,42),(57,63),(57,97),(7,80)],shoelite,4.9)
 a+=P([(57,63),(95,48),(95,83),(57,97)],shoe,4.9)
 if direction in (0,1,7):
  for y in (51,63,75):a+=L([(12,y+7),(25,y)],4.9,ivory)
 else:
  for y in (64,76):a+=L([(64,y),(75,y-11)],4.9,ivory)
 return a
changed={'head','torso','pelvis','upper_arm_left','upper_arm_right','thigh_left','thigh_right','shin_left','shin_right','foot_left','foot_right'}
all_cells=[];written=set()
for k in range(8):
 for part,info in source[str(k)].items():
  if part not in changed:continue
  r=info['independent_rect'];key=tuple(r)
  if key in written:continue
  written.add(key)
  if part=='head':a=head(k)
  elif part=='torso':a=shirtbody(k)
  elif part=='pelvis':a=pelvis()
  elif part.startswith('upper'):a=sleeve(k,part)
  elif part.startswith('thigh'):a=thigh(part)
  elif part.startswith('shin'):a=shin(part)
  else:a=slipper(k)
  # A tiny inset protects atlas borders. The rig's native pivots and
  # independent limb cell dimensions remain unchanged.
  x,y,w,h=r
  all_cells.append(f'<g transform="translate({x+1} {y+1}) scale({(w-2)/100:.6f} {(h-2)/100:.6f})">'+a+'</g>')
p=R/'assets/characters/resident_study/local_worker.svg';p.write_text('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="764" viewBox="0 0 1024 764">'+''.join(all_cells)+'</svg>\n')
print(f'{len(written)} independent cells; one original clothing family, eight native views.')
