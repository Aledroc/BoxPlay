"""Losslessly repack identical existing compatibility SpriteFrames cells.
Every animation, frame count, cell width/height and RGBA byte is preserved.
Only atlas rectangle positions change. Weapons are independent sprites and
share the exact same body animation across older weapon prefix aliases.
"""
from pathlib import Path
import hashlib,math,re,os
from PIL import Image
R=Path(__file__).resolve().parents[1];A=R/'assets';pat=re.compile(r'region = Rect2\((\d+), (\d+), (\d+), (\d+)\)')
total_before=total_after=pixels_before=pixels_after=0
for folder in [A/'characters',A/'enemies']:
 for p in sorted(folder.glob('*_frames.tres')):
  png=p.with_name(p.name.replace('_frames.tres','_sheet.png'))
  if not png.exists():continue
  txt=p.read_text();matches=pat.findall(txt)
  if not matches:continue
  im=Image.open(png);original_size=png.stat().st_size
  regions=[tuple(map(int,m)) for m in matches];sizes={(x[2],x[3]) for x in regions}
  if len(sizes)!=1:continue
  fw,fh=sizes.pop();unique={};old_to_hash={};cells=[];rgba=im.convert('RGBA')
  for x,y,w,h in regions:
   old=(x,y,w,h)
   if old in old_to_hash:continue
   cell=rgba.crop((x,y,x+w,y+h));digest=hashlib.sha256(cell.tobytes()).digest();old_to_hash[old]=digest
   if digest not in unique:
    unique[digest]=len(cells);cells.append((digest,im.crop((x,y,x+w,y+h))))
  cols=min(len(cells),max(1,2304//(fw+4)));rows=math.ceil(len(cells)/cols);size=(cols*(fw+4),rows*(fh+4))
  # Repack only when area decreases appreciably; leave exact geometry otherwise.
  if size[0]*size[1]>=im.width*im.height*.97:continue
  trans=im.info.get('transparency');empty=0
  if im.mode=='P' and isinstance(trans,bytes):empty=next((i for i,v in enumerate(trans) if v==0),0)
  elif im.mode=='P' and isinstance(trans,int):empty=trans
  packed=Image.new(im.mode,size,empty if im.mode=='P' else (0,0,0,0))
  if im.mode=='P':packed.putpalette(im.getpalette())
  if trans is not None:packed.info['transparency']=trans
  coords={}
  for i,(digest,cell) in enumerate(cells):
   x=2+(i%cols)*(fw+4);y=2+(i//cols)*(fh+4);packed.paste(cell,(x,y));coords[digest]=(x,y,fw,fh)
  def replacement(m):
   return 'region = Rect2(%d, %d, %d, %d)'%coords[old_to_hash[tuple(map(int,m.groups()))]]
  newtxt=pat.sub(replacement,txt);temp=png.with_suffix('.repack.png');packed.save(temp,optimize=True)
  # Decode the saved file and verify byte-for-byte, not merely a hash of the source.
  check=Image.open(temp).convert('RGBA')
  for digest,pos in coords.items():
   x,y,w,h=pos;actual=hashlib.sha256(check.crop((x,y,x+w,y+h)).tobytes()).digest()
   assert actual==digest,(png.name,pos,'pixel mismatch')
  os.replace(temp,png);p.write_text(newtxt)
  total_before+=original_size;total_after+=png.stat().st_size;pixels_before+=im.width*im.height;pixels_after+=size[0]*size[1]
  print(png.name,len(regions),'regions →',len(cells),'unique',im.size,'→',size,flush=True)
print('Total bytes',total_before,'→',total_after,'; RGBA pixels',pixels_before,'→',pixels_after,flush=True)
