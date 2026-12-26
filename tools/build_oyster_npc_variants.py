"""Original social NPC skins from the project's approved modular bartender.
Keep the native rig atlas cells, proportions, per-direction layering and pivots.
Only authored clothing color, hair/face accents and role-specific visible gear
change. No external images, gameplay/weapon geometry, or new rig conventions.
"""
from pathlib import Path
import copy, json, xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/lobby/blue_oyster_npcs'
SRC=OUT/'oyster_counter.svg'
NS='http://www.w3.org/2000/svg'
ET.register_namespace('',NS)
TAG=lambda n:f'{{{NS}}}{n}'
INK='#090907'
PALETTES={
 'oyster_ripple':{
 '#373b2e':'#334842','#606548':'#58746b','#828465':'#809488','#918865':'#8caa93',
 '#b6ae7d':'#b9bd95','#ac9168':'#7b6250','#ffe4b4':'#e6c19a','#e5cda0':'#a97b54',
 '#c0a57b':'#78583e','#d6bb8d':'#c49d72','#f1d7ad':'#d8b384','#4a4635':'#3e4740','#272a21':'#202b28','#92805e':'#7b8b74',
 '#b1784d':'#a16a49','#efbd87':'#d7a674','#ffe1b3':'#edc39a','#9f6945':'#8d593f',
 '#89816b':'#4c3a2a','#e7d8b2':'#a58a69','#5b594d':'#382d25','#34352d':'#282725'},
 'oyster_filing':{
 '#373b2e':'#3a4547','#606548':'#58666a','#828465':'#8b9190','#918865':'#a6aaa2',
 '#b6ae7d':'#b8baac','#ac9168':'#756f61','#ffe4b4':'#e5e0c3','#e5cda0':'#bdb5a0',
 '#c0a57b':'#979285','#d6bb8d':'#c3c0ae','#f1d7ad':'#d9d4bb','#4a4635':'#41474c','#272a21':'#20262a','#92805e':'#87928e',
 '#b1784d':'#b87e5c','#efbd87':'#edc197','#ffe1b3':'#f5d6b0','#9f6945':'#9e624c',
 '#89816b':'#654f3a','#e7d8b2':'#c4a37b','#5b594d':'#493925','#34352d':'#382e24'},
 'oyster_seam':{
 '#373b2e':'#51423a','#606548':'#82614c','#828465':'#a98866','#918865':'#b99978',
 '#b6ae7d':'#c6ad80','#ac9168':'#71513d','#ffe4b4':'#e0c3a0','#e5cda0':'#a68662',
 '#c0a57b':'#8b694d','#d6bb8d':'#b79b77','#f1d7ad':'#cdb08a','#4a4635':'#4b4534','#272a21':'#29271d','#92805e':'#91866b',
 '#b1784d':'#956546','#efbd87':'#d3a675','#ffe1b3':'#e7c696','#9f6945':'#85563c',
 '#89816b':'#675e4a','#e7d8b2':'#c9b894','#5b594d':'#554d40','#34352d':'#3b342a'},
}
TITLES={'oyster_ripple':'Рябь','oyster_filing':'Картотека','oyster_seam':'Шов'}

def poly(g,pts,fill,stroke=INK,width=1.5,opacity=None):
 d={'points':pts,'fill':fill,'stroke':stroke,'stroke-width':str(width),'stroke-linejoin':'round'}
 if opacity is not None:d['fill-opacity']=str(opacity)
 ET.SubElement(g,TAG('polygon'),d)

def line(g,pts,color,width=1.6):
 ET.SubElement(g,TAG('polyline'),{'points':pts,'fill':'none','stroke':color,'stroke-width':str(width),'stroke-linejoin':'round','stroke-linecap':'round'})

def deepest_group(g):
 while len(g) and all(ch.tag==TAG('g') for ch in g):
  g=g[0]
 return g

def front_head(g,style,d):
 # Under mirrored groups, the same near-face accents remain on the correct plane.
 front=d in (0,1,2,3,4)
 if style in ('oyster_ripple','oyster_filing') and front:
  shapes=[e for e in list(g) if e.tag in (TAG('polygon'),TAG('polyline'))]
  # Authored moustache/chin color shapes at the end of the front face.
  for e in (shapes[-2:] if d in (1,2,3) else shapes[-1:]):g.remove(e)
  if d==2:line(g,'-5,-9 0,-8 5,-9','#744936',1.8)
  elif d in (1,3):line(g,'8,-5.5 15,-7.8','#744936',1.65)
  else:line(g,'24,-8 28,-10','#744936',1.3)
 if style=='oyster_ripple':
  # Matte ear pad / cloth band, not a helmet; visible at every octant.
  if d in (2,6):
   poly(g,'-30,-47 -24,-55 -20,-51 -28,-42','#554d41')
   poly(g,'30,-47 24,-55 20,-51 28,-42','#554d41')
   for x in (-1,1):
    poly(g,f'{x*29},-35 {x*34},-33 {x*33},-15 {x*27},-17','#3b3d34')
    line(g,f'{x*30},-32 {x*30},-19','#968b6e',1.8)
   if d==2:line(g,'-30,-17 -22,-10 -15,-10','#373229',2.2)
  elif d in (1,3,5,7):
   line(g,'-29,-43 -20,-52 -2,-57','#554d41',3)
   poly(g,'-20,-25 -12,-24 -10,-10 -18,-8 -22,-14','#3b3d34')
   line(g,'-19,-22 -15,-21 -14,-12','#968b6e',1.65)
   if front:line(g,'-14,-10 -5,-6 5,-8','#373229',2)
  else:
   line(g,'-29,-43 -20,-52 8,-54 18,-42','#554d41',3)
   poly(g,'-7,-23 4,-25 9,-11 -3,-7 -9,-12','#3b3d34')
   line(g,'-4,-20 3,-21 5,-12','#968b6e')
   line(g,'3,-10 15,-7 20,-10','#373229',2)
 elif style=='oyster_filing':
  # Small wire spectacles, no opaque fill over the eyes.
  if d==2:
   poly(g,'-20,-30 -5,-30 -4,-16 -18,-15','none','#383c3b',2.2)
   poly(g,'5,-30 20,-30 18,-15 4,-16','none','#383c3b',2.2)
   line(g,'-5,-24 0,-26 5,-24','#383c3b',1.9)
   line(g,'-18,-29 -12,-29','#e1d7bb',1.1);line(g,'7,-29 14,-29','#e1d7bb',1.1)
  elif d in (1,3):
   poly(g,'-.6,-19.7 9,-23 9,-9.6 -.4,-6.8','none','#383c3b',1.8)
   poly(g,'15.3,-25.1 24.7,-28.3 24.4,-15.5 15.3,-12.1','none','#383c3b',1.8)
   line(g,'9,-18.4 15.3,-20.4','#383c3b',1.6)
   line(g,'-.6,-18 -14,-15','#383c3b',1.6)
  elif front:
   poly(g,'21.5,-25.2 29,-28 28.5,-14.5 21.3,-11.2','none','#383c3b',1.8)
   line(g,'21.5,-24 -1,-16','#383c3b',1.7)
 else:
  # Weathered mechanic's cloth cap: low crown, contrast seam, short visor.
  if d in (2,6):
   poly(g,'-29,-53 -24,-62 22,-62 29,-53 27,-43 -29,-43','#626744')
   poly(g,'-26,-59 21,-59 26,-53 -28,-53','#92976a','none',0)
   line(g,'-22,-47 22,-47','#a7aa75',1.2)
   if d==2:poly(g,'-27,-45 27,-45 31,-39 -31,-39','#343c2c')
  else:
   poly(g,'-30,-48 4,-62 30,-49 -5,-36 30,-44 28,-38 -5,-27 -30,-39','#626744')
   poly(g,'-28,-48 3,-60 26,-50 -5,-40','#92976a','none',0)
   line(g,'-27,-42 -5,-32 27,-43','#a7aa75',1.3)
   if front:poly(g,'-5,-28 28,-40 33,-35 1,-23','#343c2c')

def make_variant(style):
 root=ET.parse(SRC).getroot()
 for group in root:
  name=group.get('id','')
  if '_' not in name:continue
  prefix,part=name.split('_',1)
  d=int(prefix[1:])
  cmap=PALETTES[style]
  for e in group.iter():
   for attr in ('fill','stroke'):
    val=e.get(attr)
    if val in cmap:e.set(attr,cmap[val])
  g=deepest_group(group)
  if part=='head':front_head(g,style,d)
  elif part=='torso' and d in (0,1,2,3,4):
   if style=='oyster_ripple':
    poly(g,'-10,0 1,4 11,0 5,11 0,14 -5,7','#a55f42')
    line(g,'-7,1 0,7 6,4','#d69467',1.6)
   elif style=='oyster_filing':
    poly(g,'-11,13 5,16 5,27 -11,23','#b6ad91')
    line(g,'-9,15 3,18 -1,20','#ded3b6',1.4)
    line(g,'-7,19 1,21','#595d54',1.3)
   else:
    poly(g,'-12,9 1,12 2,24 -11,22','#6d503b')
    line(g,'-10,11 -9,20 0,22','#ccb18b',1.4)
    line(g,'-4,10 -2,20','#bd9d71',1.2)
 return root

if __name__=='__main__':
 registry=json.loads((OUT/'rigs.json').read_text())
 base=registry['skins']['oyster_counter']
 for style in PALETTES:
  root=make_variant(style)
  ET.ElementTree(root).write(OUT/(style+'.svg'),encoding='unicode',xml_declaration=False)
  rig=copy.deepcopy(base);rig['title']=TITLES[style];rig['atlas']='res://assets/lobby/blue_oyster_npcs/'+style+'.svg'
  registry['skins'][style]=rig
 (OUT/'rigs.json').write_text(json.dumps(registry,ensure_ascii=False,separators=(',',':'))+'\n')
 print('3 original accessory and palette variants; 8 directions x 15 parts each')
