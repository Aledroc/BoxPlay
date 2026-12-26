"""Bake drivable-jeep layers from the original Black Lotus vector art. No external images."""
from pathlib import Path
import tempfile, subprocess
from PIL import Image
root=Path(__file__).resolve().parents[1]
dst=root/'assets/vehicles/jeep_motion';dst.mkdir(parents=True,exist_ok=True)
with tempfile.TemporaryDirectory() as temp:
    subprocess.run(['node',str(root/'tools/escort_jeep.mjs'),'--drive-motion',temp],check=True,cwd=root)
    body_layout='extends RefCounted\n# Generated packed artwork bounds, with exact source offsets.\n'
    for svg in sorted(Path(temp).glob('*.svg')):
        out=svg.with_suffix('.png')
        subprocess.run(['inkscape',str(svg),'--export-filename='+str(out)],check=True)
        img=Image.open(out).convert('RGBA')
        if svg.stem!='tires':
            seat=svg.stem=='seats';count=256 if seat else 64;cols=16 if seat else 8
            tiles=[]
            for i in range(count):
                x=(i%cols)*288;y=(i//cols)*288
                tile=img.crop((x,y,x+288,y+288))
                box=tile.getchannel('A').getbbox() or (0,0,1,1)
                tiles.append((tile.crop(box),box))
            sw=max(v[0].width for v in tiles)+4;sh=max(v[0].height for v in tiles)+4
            img=Image.new('RGBA',(8*sw,(count//8)*sh))
            for i,(piece,box) in enumerate(tiles):
                img.paste(piece,((i%8)*sw+2,(i//8)*sh+2))
            prefix='' if seat else svg.stem.upper()+'_'
            code='const %sSIZE:=Vector2(%s,%s)\nconst %sORIGINS:=['%(prefix,sw,sh,prefix)
            code+=','.join('Vector2(%s,%s)'%(box[0]-2,box[1]-2) for _,box in tiles)+']\n'
            if seat:(dst/'seat_layout.gd').write_text('extends RefCounted\n# Generated packed seat artwork bounds.\n'+code)
            else:body_layout+=code
        img.save(dst/(svg.stem+'.png'),optimize=True)
        print(svg.stem,img.size,flush=True)
    (dst/'body_layout.gd').write_text(body_layout)

# A painted-light companion to the original cone: continuous falloff and
# no discrete bands. The vehicle uses the normal Godot PointLight2D.
import numpy as np
w,h=320,160
Y,X=np.mgrid[:h,:w].astype(np.float32)
p=X/(w-1);q=np.abs(Y-h/2);spread=13+48*p**.82
ratio=q/np.maximum(spread,.01)
# Feather only the lower ground pool smoothly to zero along both sides
# and its far end. The airborne beam and visible lens art are independent.
edge_t=np.clip((1.35-ratio)/.68,0,1)
edge_t=edge_t*edge_t*(3-2*edge_t)
cross=np.exp(-1.85*ratio**2)*edge_t
end_t=np.clip((1-p)/.32,0,1)
end_t=end_t*end_t*(3-2*end_t)
fade=(1-p)**1.35*end_t
rise=np.clip((p-.015)/.22,0,1);rise=rise*rise*(3-2*rise)
# Source continuity is handled by the painted lens-to-road ray. Do not
# create a second small pool directly under the elevated bulb/chassis.
alpha=np.clip(.68*cross*fade*rise,0,.72)
pixels=np.ones((h,w,4),np.uint8)*255
pixels[:,:,3]=np.round(alpha*255).astype(np.uint8)
Image.fromarray(pixels,'RGBA').save(root/'assets/effects/jeep_headlamp_soft.png',optimize=True)

# A short, feathered source-to-road visual scattering path. It is drawn
# behind the native vehicle artwork so only the exposed part is visible.
w,h=128,64
Y,X=np.mgrid[:h,:w].astype(np.float32);p=X/(w-1);q=np.abs(Y-h/2)
spread=3+24*p**.78;ratio=q/np.maximum(spread,.01)
cross=np.exp(-2.*ratio**2)*np.clip((1.1-ratio)/.31,0,1)
alpha=np.clip(cross*(1-p)**.58*np.clip(p/.04,0,1),0,1)
pixels=np.ones((h,w,4),np.uint8)*255;pixels[:,:,3]=np.round(alpha*255).astype(np.uint8)
Image.fromarray(pixels,'RGBA').save(root/'assets/effects/jeep_light_descent.png',optimize=True)
