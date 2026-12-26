"""Private physical surface atlas: reuse the native orthographic vectors."""
from pathlib import Path
import tempfile, subprocess
from PIL import Image
root=Path(__file__).resolve().parents[1]
dst=root/'assets/vehicles/jeep_motion';dst.mkdir(parents=True,exist_ok=True)
with tempfile.TemporaryDirectory() as temp:
    subprocess.run(['node',str(root/'tools/escort_jeep.mjs'),'--drive-parts',temp],check=True,cwd=root)
    layout='extends RefCounted\n# Generated physical surface bounds. Exact source camera origins.\nconst PARTS:={\n'
    for svg in sorted(Path(temp).glob('*.svg')):
        out=svg.with_suffix('.png')
        subprocess.run(['inkscape',str(svg),'--export-filename='+str(out)],check=True)
        raw=Image.open(out).convert('RGBA');tiles=[]
        for i in range(64):
            x=(i%8)*288;y=(i//8)*288;tile=raw.crop((x,y,x+288,y+288));b=tile.getchannel('A').getbbox() or (0,0,1,1);tiles.append((tile.crop(b),b))
        sw=max(v[0].width for v in tiles)+4;sh=max(v[0].height for v in tiles)+4
        img=Image.new('RGBA',(8*sw,8*sh))
        for i,(piece,b) in enumerate(tiles):img.paste(piece,((i%8)*sw+2,(i//8)*sh+2))
        name='part_'+svg.stem
        img.save(dst/(name+'.png'),optimize=True)
        layout += '"'+svg.stem+'":{ "size":Vector2(%s,%s), "origins":['%(sw,sh)+','.join('Vector2(%s,%s)'%(b[0]-2,b[1]-2) for _,b in tiles)+']},\n'
        print(name,img.size,flush=True)
    (dst/'part_layout.gd').write_text(layout+'}\n')
