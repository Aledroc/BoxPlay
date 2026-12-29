"""New ordinary infected artwork over the original native projection grid.
No RGB from donor sprites is reused; each piece has an independently drawn contour.
"""
from pathlib import Path
from PIL import Image,ImageDraw,ImageOps
import json
ROOT=Path(__file__).resolve().parents[1]
SKINS=ROOT/'assets/characters/skeletons'
INK='#15140f';SKIN='#aaa58a';SHADE='#77765e';LIGHT='#d4c8a9'
PALETTE={
 'jungle':('#465039','#757f54','#a4a77b','#393d2a'),
 'rice_paddy':('#726044','#b29a6c','#d4c394','#59462f'),
 'swamp':('#404943','#66776a','#a1b29b','#303b37'),
 'rocks':('#827c68','#bdb59a','#e0d1b3','#5d594b')}
class Canvas:
 def __init__(self,size):
  self.size=size;self.w,self.h=size; self.k=4
  self.im=Image.new('RGBA',(self.w*4,self.h*4));self.d=ImageDraw.Draw(self.im)
 def xy(self,pts):return [(round(x*self.w*4/100),round(y*self.h*4/100)) for x,y in pts]
 def p(self,pts,color,width=4):
  a=self.xy(pts);self.d.polygon(a,fill=color)
  if width:self.d.line(a+[a[0]],fill=INK,width=max(1,round(width*4)),joint='curve')
 def f(self,pts,color):self.p(pts,color,0)
 def l(self,pts,color=INK,width=2):self.d.line(self.xy(pts),fill=color,width=max(1,round(width*4)),joint='curve')
 def finish(self):return self.im.resize(self.size,Image.Resampling.LANCZOS)
def head(size,d,b):
 if d in (3,4,7):return ImageOps.mirror(head(size,{3:1,4:0,7:5}[d],b))
 c=Canvas(size);p,f,l=c.p,c.f,c.l; dark,mid,hi,base=PALETTE[b];rear=d>=5
 # Face occupies the native lower helmet volume; the taller crown is only headwear.
 if d in (2,6):seam=50;pts=[(18,30),(39,16),(62,16),(82,30),(82,78),(63,95),(37,95),(18,78)]
 elif d==0:seam=56;pts=[(17,34),(45,15),(72,20),(85,40),(85,78),(65,96),(39,87),(17,74)]
 else:seam=48;pts=[(16,35),(51,16),(83,27),(85,75),(49,96),(16,81)]
 p(pts,SHADE,5)
 if d in (2,6):
  p([(18,31),(40,21),(62,21),(82,31),(82,78),(63,95),(37,95),(18,78)],SKIN if not rear else SHADE,4)
  f([(23,39),(40,28),(61,28),(77,39),(77,75),(61,89),(38,89),(23,75)],LIGHT if not rear else '#98937c')
 else:
  p([(seam,48),(83,30),(85,75),(49 if d!=0 else 65,95),(seam,86)],SKIN if not rear else '#8b8770',4)
  f([(seam+4,50),(79,35),(80,73),(53 if d!=0 else 65,89),(seam+4,83)],LIGHT if not rear else '#a7a189')
  f([(20,40),(seam-4,51),(seam-4,84),(20,77)],'#96917a')
 if not rear:
  if d==2:
   p([(30,58),(43,58),(43,71),(30,71)],INK,0);p([(57,58),(70,58),(70,71),(57,71)],INK,0)
   p([(42,81),(59,80),(58,86),(44,86)],'#474536',0)
  else:
   p([(seam+7,59),(seam+15,55),(seam+15,68),(seam+7,72)],INK,0)
   if d==1:p([(73,49),(81,45),(81,59),(73,63)],INK,0)
   p([(seam+7,80),(seam+21,75),(seam+20,81),(seam+8,85)],'#474536',0)
 if not rear and d not in (2,6):
  l([(23,62),(31,58)],'#d0c3a4',2.4);l([(23,69),(29,65)],'#d0c3a4',2)
 # Different hats, haircuts and bandage shapes. Rear views contain no eyes.
 if b=='rice_paddy':
  p([(5,44),(22,30),(49,3),(79,29),(96,40),(97,49),(79,56),(50,62),(21,57),(3,51)],'#8b7442',5)
  f([(9,44),(49,8),(49,56),(21,52)],'#b9a36a')
  f([(49,8),(91,42),(92,48),(79,51),(50,56)],'#d6c58e')
  for x,y in ((19,42),(33,29),(68,30),(83,41)):l([(49,12),(x,y)],'#917a43',2.2)
  l([(9,48),(21,53),(50,58),(79,52),(91,46)],'#64532d',3)
 elif b=='jungle':
  p([(9,35),(16,18),(43,6),(72,10),(88,24),(91,43),(97,53),(67,62),(45,57),(19,65),(7,53)],base,5)
  f([(15,32),(22,20),(43,11),(70,16),(82,27),(85,41),(62,45),(42,39),(20,46)],mid)
  p([(8,51),(42,43),(67,49),(92,43),(96,53),(66,59),(43,52),(13,62)],dark,3)
  l([(19,27),(32,20),(42,18)],hi,3)
  p([(14,35),(6,26),(8,15),(21,27),(27,38)],'#596439',2.5);l([(10,23),(24,38)],'#aab477',2)
 elif b=='swamp':
  p([(15,40),(15,26),(28,15),(50,10),(72,16),(85,31),(87,47),(75,43),(65,51),(56,43),(43,51),(34,43),(24,48),(16,62)],'#383c2c',4)
  f([(19,29),(30,19),(50,14),(70,20),(81,32),(74,41),(62,40),(46,33),(34,40),(23,35)],'#535643')
  l([(29,21),(24,39),(20,49)],'#a4a084',2.8)
  p([(16,45),(25,49),(23,66),(16,78),(12,68)],'#5c6044',2.5)
  if rear:l([(43,40),(38,55),(40,68)],'#888970',3)
 else:
  p([(16,37),(20,23),(40,13),(65,15),(83,28),(85,45),(76,51),(65,45),(51,48),(39,45),(27,53),(16,49)],'#57503d',4)
  f([(23,25),(41,17),(64,20),(78,30),(80,41),(62,36),(43,34),(27,42)],'#84775d')
  p([(15,38),(46,47),(84,36),(85,49),(47,60),(16,51)],'#a89e82',3)
  f([(19,40),(46,51),(80,40),(81,45),(47,56),(20,48)],'#e0d5b9')
  l([(31,44),(33,53)],'#756d58',2)
  p([(15,42),(7,48),(10,59),(18,55),(19,47)],'#b2a68a',2.5)
 return c.finish()
def torso(size,d,b):
 if d in (3,4,7):return ImageOps.mirror(torso(size,{3:1,4:0,7:5}[d],b))
 c=Canvas(size);p,f,l=c.p,c.f,c.l;dark,mid,hi,base=PALETTE[b];rear=d>=5
 # Native shoulders and waist, varied shirt hems and collar; side is narrow.
 seam=41 if d==0 else 46 if d in (1,5) else 50
 hem={'jungle':[(91,80),(82,92),(73,85),(62,96),(49,86),(37,97),(23,87),(12,93)],
 'rice_paddy':[(91,87),(75,90),(64,94),(50,91),(39,98),(26,88),(12,90)],
 'swamp':[(92,84),(81,95),(68,88),(54,94),(41,88),(27,96),(12,88)],
 'rocks':[(90,77),(84,88),(71,84),(68,96),(53,89),(42,97),(28,87),(11,93)]}[b]
 body=[(9,27),(22,15),(35,5),(65,5),(78,16),(94,31)]+hem+[(9,55)]
 p(body,dark,5)
 f([(13,29),(25,18),(37,10),(63,10),(76,20),(88,33),(87,80),(79,85),(72,79),(62,89),(49,82),(37,89),(25,82),(15,85)],mid)
 f([(13,30),(26,19),(seam,29),(seam-4,83),(37,89),(25,82),(15,85)],dark)
 if rear:
  p([(25,16),(36,7),(64,7),(77,17),(64,25),(36,25)],base,3.8)
  l([(18,37),(seam,29),(83,37)],base,4)
  l([(seam,32),(seam,83)],dark,3)
 else:
  p([(34,8),(50,11),(66,8),(61,30),(50,40),(39,30)],SHADE,3.5)
  if b=='rice_paddy':
   p([(24,16),(39,13),(48,32),(39,42),(22,29)],hi,3)
   p([(61,13),(77,18),(82,29),(61,42),(51,32)],hi,3)
   l([(seam,40),(seam,84)],base,3.5)
   for y in (46,59,73):p([(seam+3,y),(seam+7,y),(seam+7,y+4),(seam+3,y+4)],base,0)
  elif b=='swamp':
   p([(23,16),(36,15),(39,39),(63,39),(67,15),(78,20),(73,60),(78,86),(48,91),(23,85),(29,60)],base,4)
   p([(36,41),(65,41),(69,60),(32,61)],mid,3);l([(39,46),(62,46)],hi,2.4)
   p([(25,24),(35,25),(35,31),(25,31)],hi,2)
  else:
   p([(25,14),(36,10),(48,32),(39,40),(23,25)],hi,3)
   p([(63,10),(77,19),(82,27),(61,40),(51,32)],mid,3)
   l([(seam,37),(seam-2,85)],base,3.6)
   if b=='jungle':
    p([(58,48),(80,45),(84,64),(59,68)],dark,3.8);p([(57,47),(81,42),(83,51),(61,56)],hi,2.5)
    p([(14,50),(29,43),(40,58),(27,72)],mid,3);l([(19,52),(29,48)],hi,2)
   else:
    p([(61,44),(83,42),(83,61),(61,65)],'#d0c3a6',3)
    p([(69,48),(75,47),(75,51),(79,50),(79,56),(75,57),(75,61),(69,62),(69,58),(65,59),(65,53),(69,52)],'#965947',0)
 if b=='rice_paddy':
  l([(16,48),(36,55)],'#89714b',2.5);l([(18,60),(35,67)],'#89714b',2.5)
 elif b=='swamp':
  p([(17,68),(24,54),(35,63),(29,73),(37,84),(24,87)],'#515b3e',2.4)
  l([(22,67),(29,78)],'#9da37c',2)
 elif b=='rocks':
  l([(16,68),(31,73),(28,81)],'#615a4b',2)
 else:
  l([(16,31),(29,25)],hi,3)
 return c.finish()
def limb(size,name,b,direction=1):
 c=Canvas(size);p,f,l=c.p,c.f,c.l;dark,mid,hi,base=PALETTE[b];left=name.endswith('left')
 if name=='pelvis':
  p([(7,25),(33,8),(74,8),(92,25),(97,79),(68,90),(54,83),(38,94),(8,80)],base,3.5)
  p([(9,26),(47,38),(91,24),(94,46),(48,58),(9,45)],mid,2.6)
  p([(42,33),(58,33),(59,50),(42,52)],hi,2)
 elif name.startswith('upper_arm'):
  pts=[(35,5),(73,3),(94,22),(82,43),(63,61),(66,86),(51,97),(29,90),(20,67),(13,42),(19,20)] if left else [(15,6),(62,3),(85,26),(76,54),(91,78),(75,97),(45,91),(37,70),(16,55),(8,28)]
  p(pts,SHADE,3.1)
  f([(30,11),(68,8),(82,25),(71,44),(53,60),(57,84),(48,91),(34,85),(27,66),(21,42)],SKIN)
  # Sleeves have different lengths and shapes.
  cutoff={'jungle':52,'rice_paddy':33,'swamp':66,'rocks':43}[b]
  a=[(35,5),(73,3),(94,22),(82,43),(65,cutoff),(47,cutoff-7),(29,cutoff+5),(13,42),(19,20)] if left else [(15,6),(62,3),(85,26),(76,cutoff),(57,cutoff+7),(39,cutoff-4),(16,cutoff+3),(8,28)]
  p(a,dark,3.3);f(a[:3]+[(69,29),(43,cutoff-5),(24,cutoff-5)],mid)
  l([(27,19),(48,12)],hi,2)
 elif name.startswith('forearm'):
  a=[(33,5),(86,17),(74,46),(89,78),(66,96),(35,91),(14,56)] if left else [(13,15),(68,4),(73,36),(93,74),(66,96),(37,90),(23,60)]
  p(a,SHADE,3.2);f([(36,10),(74,20),(63,46),(76,77),(62,89),(41,84),(23,54)] if left else [(21,19),(60,10),(62,37),(80,74),(62,88),(42,83),(33,58)],SKIN)
  if b=='rocks' or (b=='jungle' and left):
   p([(22,44),(68,37),(82,61),(31,72)],mid,2.4);l([(28,49),(73,46)],hi,2);l([(35,61),(77,55)],dark,2)
  elif b=='swamp':l([(28,45),(45,58),(40,76)],'#536047',3)
 elif name.startswith('hand'):
  a=[(25,6),(67,4),(88,25),(95,52),(78,75),(65,94),(46,89),(32,94),(20,80),(7,64),(9,32)]
  p(a,SHADE,3.5);f([(29,12),(63,10),(81,29),(86,51),(71,71),(62,87),(48,80),(34,88),(23,74),(15,62),(17,34)],SKIN)
  f([(31,14),(61,13),(77,29),(66,38),(37,36),(22,46),(20,34)],LIGHT)
  l([(28,68),(34,87)],INK,2.8);l([(49,65),(48,85)],INK,2.5);l([(69,59),(62,82)],INK,2.5)
 elif name.startswith('thigh'):
  a=[(8,24),(77,5),(94,27),(86,88),(69,80),(55,96),(42,83),(23,94),(12,78)] if left else [(18,5),(87,20),(94,42),(90,88),(68,82),(54,96),(37,86),(18,94),(10,65),(6,25)]
  p(a,dark,4);f([(15,27),(74,11),(86,29),(79,77),(66,73),(53,86),(42,75),(24,85),(19,72)] if left else [(22,11),(80,25),(86,42),(83,79),(66,74),(53,86),(36,76),(22,84),(17,65),(14,29)],mid)
  l([(15,36),(77,24)] if left else [(18,29),(84,44)],base,3)
  if b=='jungle' or b=='swamp':p([(28,43),(62,37),(69,61),(32,68)],dark,2.8);l([(31,45),(61,41)],hi,2)
  elif b=='rocks':l([(26,55),(47,52),(48,71)],hi,3)
  else:l([(24,48),(35,64),(34,79)],base,2.6)
 elif name.startswith('shin'):
  a=[(16,21),(74,6),(92,31),(84,80),(66,96),(27,91),(12,75)] if left else [(25,6),(83,23),(89,64),(78,90),(39,96),(18,79),(12,41)]
  p(a,SHADE,3.2);f([(22,25),(70,12),(83,34),(76,78),(63,89),(32,84),(20,70)] if left else [(29,12),(76,27),(81,62),(70,83),(43,89),(25,75),(20,42)],SKIN)
  end={'jungle':64,'rice_paddy':47,'swamp':91,'rocks':54}[b]
  top=a[:3]+[(77,end),(64,end-8),(50,end+2),(35,end-8),(18,end)]
  p(top,dark,3);f(top[:3]+[(68,end-15),(48,end-9),(25,end-10)],mid)
  if b=='rocks':p([(24,53),(76,48),(80,64),(29,74)],mid,2.4);l([(30,57),(76,54)],hi,2)
 elif name.startswith('foot'):
  # Both feet point in the same world direction. Dedicated native
  # front/rear projections do not reuse the mirrored side view.
  if direction in (2,6):
   rear=direction==6
   p([(18,5),(82,5),(84,43),(94,60),(93,91),(7,91),(6,60),(16,43)],base,3.8)
   p([(20,8),(80,8),(80,42),(20,42)],dark,3)
   f([(25,12),(75,12),(75,36),(25,36)],mid)
   p([(16,45),(84,45),(90,62),(10,62)],mid if rear else hi,2.7)
   p([(9,63),(91,63),(91,90),(9,90)],base,3)
   if b=='rice_paddy':
    p([(13,49),(87,49),(91,65),(89,84),(11,84),(9,65)],SKIN,3)
    l([(19,55),(50,75),(82,55)],base,5)
   else:
    x=16 if left else 68
    l([(x,69),(x+15,69)],hi,2.6);l([(x,78),(x+15,78)],hi,2.6)
  else:
   # Side and 3/4: ankle centered at native heel, nose projected sideways.
   a=[(13,5),(57,5),(57,34),(92,47),(96,76),(71,95),(25,95),(5,78),(5,49)]
   p(a,base,3.8)
   p([(14,9),(53,9),(53,35),(89,48),(65,65),(8,49)],dark,3)
   f([(18,13),(48,13),(48,37),(77,49),(64,56),(14,43)],mid)
   p([(8,54),(65,68),(93,53),(93,75),(69,91),(28,91),(8,76)],base,3)
   if b=='rice_paddy':
    p([(10,46),(53,35),(90,49),(94,68),(67,86),(31,86),(8,69)],SKIN,3)
    p([(7,63),(32,78),(67,80),(94,62),(95,75),(67,94),(30,92),(5,77)],'#59462f',3);l([(17,53),(53,72),(82,54)],'#54462e',5)
   else:
    if left:
     l([(13,63),(41,75)],hi,2.5);l([(13,72),(36,82)],hi,2.5)
    else:
     l([(72,73),(87,65)],hi,2.5);l([(73,82),(87,74)],hi,2.5)
    if b=='swamp':p([(12,69),(36,79),(65,76),(61,87),(32,88),(11,76)],'#76805b',0)
   if direction in (3,4,5):c.im=ImageOps.mirror(c.im)
 return c.finish()
def generate():
 data=json.loads((SKINS/'index.json').read_text())['skins']['zombie']
 src=Image.open(ROOT/data['atlas'].removeprefix('res://'))
 for b in PALETTE:
  sheet=Image.new('RGBA',src.size);seen=set()
  for d,parts in data['directions'].items():
   for name,info in parts.items():
    r=tuple(info['independent_rect'])
    if r in seen:continue
    seen.add(r);x,y,w,h=r
    if name=='head':a=head((w,h),int(d),b)
    elif name=='torso':a=torso((w,h),int(d),b)
    else:a=limb((w,h),name,b,int(d))
    assert a.getbbox()
    sheet.paste(a,(x,y))
  sheet.save(SKINS/'variants'/f'zombie_{b}.webp',lossless=True,quality=95,method=5,exact=True)
  print(b,len(seen))
if __name__=='__main__':generate()
