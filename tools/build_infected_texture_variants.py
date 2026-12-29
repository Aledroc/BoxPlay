"""Generate native infected surface variants from the approved rig atlases.

All artwork stays inside the original alpha and part rectangles; the original
facets, ink contours, pivots, meshes and damage masks are retained.
"""
from pathlib import Path
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SKINS = ROOT / 'assets/characters/skeletons'
TYPES = ('zombie','runner','devil','screamer','spitter','swamper','bomber','tank')
# Body material offsets (two distinct palettes, not a global actor tint).
PALETTES = {
    'zombie': ((31,5,-12),(-20,5,24)),
    'runner': ((28,6,-13),(-17,5,16)),
    'devil': ((24,16,-7),(-22,-7,4)),
    'screamer': ((24,4,-18),(-17,8,19)),
    'spitter': ((22,3,-15),(-14,14,9)),
    'swamper': ((29,-9,-18),(-15,19,7)),
    'bomber': ((25,-5,-19),(-19,7,20)),
    'tank': ((24,5,-20),(-20,6,19)),
}
# Painted textile/metal/skin details; muted colors borrowed from native art.
DETAILS = {
    'zombie': ((145,125,83),(106,119,108)),
    'runner': ((129,108,76),(121,128,112)),
    'devil': ((199,124,62),(126,48,42)),
    'screamer': ((145,117,67),(108,116,94)),
    'spitter': ((145,117,80),(109,126,104)),
    'swamper': ((136,116,52),(99,120,71)),
    'bomber': ((162,125,70),(109,127,116)),
    'tank': ((166,139,92),(107,124,121)),
}
def patch(im, kind, part, direction, variant):
    p = np.array(im.convert('RGBA'))
    src = p.copy()
    rgb = p[:,:,:3].astype(float)
    rr,gg,bb = rgb.transpose(2,0,1)
    lum = .299*rr + .587*gg + .114*bb
    # Ink remains black, highlights shading remains; purple sacs, eyes and
    # horn accents in the special types keep their class identity.
    muted = (np.maximum.reduce([rr,gg,bb])-np.minimum.reduce([rr,gg,bb]) < 90)
    accent = ((bb > gg+13) & (rr > gg+10)) | ((rr>gg+45) & (gg>bb+25))
    material = (lum>48) & (lum<222) & muted & ~accent & (p[:,:,3]>0)
    amount = np.clip((lum-48)/40,0,1)*np.clip((222-lum)/50,0,1)
    # Subtle variation in all original material colors, preserve face values.
    shift = np.array(PALETTES[kind][variant-1])
    if part in ('hand_left','hand_right','forearm_left','forearm_right'): shift=shift*.26
    if part=='head':
        # The exposed face remains almost unchanged; the helmet, cap and
        # scalp facets carry most of the new surface treatment.
        yy=np.indices(lum.shape)[0]/max(1,im.height-1)
        amount*=np.where(yy<.49,1.,.24)
    if kind=='runner':
        amount*=.60
    rgb += material[:,:,None]*amount[:,:,None]*shift
    p[:,:,:3] = np.clip(rgb,0,255).astype('uint8')
    if part not in ('head','torso','upper_arm_left','upper_arm_right'): return Image.fromarray(p)
    w,h=im.size
    if min(w,h)<25: return Image.fromarray(p)
    # Decals are drawn in the part's own front/side/back projection. Existing
    # dark structural seams and eyes occlude them, as do the original edges.
    reverse = direction in (3,4,5)
    rear = direction in (5,6,7)
    front = direction in (1,2,3)
    # Four native surface families: cloth patches, weathered bone, plated
    # armor and organic growth. Shapes intentionally not repeated on all types.
    base = DETAILS[kind][variant-1]
    dark = (49,45,34)
    lit = tuple(min(238,v+32) for v in base)
    mark=Image.new('RGBA',(w,h));draw=ImageDraw.Draw(mark)
    def xy(x,y): return (round((1-x if reverse else x)*w),round(y*h))
    def poly(pts,c):draw.polygon([xy(*q) for q in pts], fill=c)
    def line(pts,c,width=.023):draw.line([xy(*q) for q in pts],fill=c,width=max(1,round(min(w,h)*width)),joint='curve')
    if part.startswith('upper_arm'):
        # Cloth sleeve/plate panel follows each independently painted limb.
        # Bare bone gets just a fine weathering mark, never a new silhouette.
        if kind=='runner':
            line([(.30,.30),(.46,.39),(.41,.52)],dark,.055)
            if variant==2:line([(.43,.39),(.62,.44)],base,.05)
        elif kind in ('swamper','spitter'):
            poly([(.28,.29),(.56,.23),(.71,.42),(.42,.51)],dark)
            poly([(.32,.30),(.55,.27),(.65,.41),(.42,.47)],base)
            line([(.34,.30),(.55,.27)],lit,.025)
        else:
            # One cloth repair, one contrasting wrap with visible sewn seam.
            if variant==1:
                poly([(.12,.48),(.80,.35),(.89,.59),(.20,.71)],dark)
                poly([(.17,.49),(.77,.40),(.83,.57),(.23,.66)],base)
                line([(.18,.50),(.77,.40)],lit,.035)
            else:
                for q in (0.,.16):
                    poly([(.15,.43+q),(.83,.31+q),(.87,.41+q),(.20,.55+q)],dark)
                    poly([(.19,.44+q),(.79,.34+q),(.82,.40+q),(.23,.51+q)],lit)
    elif part=='head':
        if kind in ('zombie','bomber','tank'):
            # Sloped tape and fabric repair on helmet's near flank or rear.
            if variant==1:
                poly([(.19,.28),(.42,.17),(.46,.29),(.24,.43)],dark)
                poly([(.21,.28),(.40,.20),(.43,.29),(.24,.39)],base)
                line([(.22,.28),(.40,.20)],lit,.018)
            else:
                poly([(.19,.32),(.39,.25),(.40,.31),(.20,.39)],dark)
                poly([(.21,.33),(.37,.27),(.38,.30),(.22,.36)],base)
                line([(.26,.30),(.25,.36)],lit,.02)
        elif kind=='swamper':
            # Small brown/green folded leaf, following existing foliage.
            x=.28 if not rear else .48
            poly([(x-.10,.26),(x+.07,.16),(x+.11,.29),(x+.01,.42)],dark)
            poly([(x-.07,.26),(x+.05,.19),(x+.08,.28),(x+.01,.37)],base)
            line([(x+.04,.21),(x+.01,.36)],lit,.018)
        elif kind=='devil':
            # Chipped paint on the original horned plate.
            line([(.25,.37),(.31,.28),(.36,.32)],dark,.04)
            line([(.25,.36),(.31,.29)],lit,.021)
            if variant==2:line([(.30,.39),(.35,.36)],base,.03)
        else:
            # Bone/skin weathering, extra angular wear on side/top; never eyes.
            if variant==1:
                line([(.24,.20),(.29,.26),(.26,.34),(.34,.38)],dark,.036)
                line([(.30,.26),(.32,.33)],lit,.017)
            else:
                poly([(.22,.23),(.36,.20),(.39,.26),(.26,.31)],dark)
                poly([(.24,.23),(.35,.22),(.37,.25),(.27,.29)],base)
                line([(.24,.23),(.35,.22)],lit,.018)
    elif kind in ('zombie','screamer','bomber','tank','devil'):
        # The near facing panel only, clear repair/insignia with ink and bevel.
        cx=.43 if front or rear else .38
        cy=.62 if kind in ('zombie','screamer') else .68
        if kind=='bomber':cx=.24;cy=.70
        sx=.21 if kind in ('zombie','tank','bomber') else .16
        sy=.15
        if variant==1:
            poly([(cx-sx,cy-sy*.65),(cx+sx*.7,cy-sy),(cx+sx,cy+sy*.58),(cx-sx*.8,cy+sy)],dark)
            poly([(cx-sx*.8,cy-sy*.52),(cx+sx*.55,cy-sy*.77),(cx+sx*.76,cy+sy*.43),(cx-sx*.62,cy+sy*.75)],base)
            line([(cx-sx*.76,cy-sy*.51),(cx+sx*.55,cy-sy*.77)],lit,.019)
            line([(cx-sx*.30,cy+.01),(cx+sx*.35,cy-.025)],dark,.022)
        else:
            for j in range(2):
                yy=cy+(.07*j-.055)
                poly([(cx-sx,yy-.025),(cx+sx,yy-.08),(cx+sx,yy-.024),(cx-sx,yy+.035)],dark)
                poly([(cx-sx*.84,yy-.017),(cx+sx*.86,yy-.065),(cx+sx*.86,yy-.034),(cx-sx*.84,yy+.018)],base)
    elif kind=='runner':
        # Stained bone facets and irregular fissure, not a new skeleton.
        line([(.36,.28),(.48,.35),(.44,.45),(.55,.54)],dark,.045)
        line([(.48,.35),(.57,.30)],base,.026)
        if variant==2:line([(.36,.66),(.45,.71),(.40,.78)],base,.045)
    else:
        # Distinct clustered leaf/lichen plaques on the original torso.
        cx=.32 if kind=='swamper' else .43
        cy=.62 if not rear else .48
        for i in range(2 if variant==1 else 3):
            x=cx+i*.105;y=cy-.06*(i%2)
            poly([(x-.07,y),(x-.015,y-.09),(x+.07,y-.03),(x+.03,y+.075)],dark)
            poly([(x-.045,y),(x-.01,y-.063),(x+.05,y-.025),(x+.025,y+.048)],base)
            line([(x-.01,y-.063),(x+.05,y-.025)],lit,.014)
    # Restrict surface art to the solid inner artwork; original alpha and
    # existing dark ink remain identical. No new silhouette or damage.
    safe_accent = ((rr>gg+45) & (gg>bb+25)) if kind=='devil' else accent
    allowed=Image.fromarray(((src[:,:,3]>=245)&(lum>57)&(lum<221)&~safe_accent).astype('uint8')*255)
    allowed=allowed.filter(ImageFilter.MinFilter(3))
    mm=np.array(mark)
    mm[:,:,3]=np.minimum(mm[:,:,3],np.array(allowed))
    out=Image.alpha_composite(Image.fromarray(p),Image.fromarray(mm))
    out.putalpha(im.getchannel('A'))
    return out

def main():
    data=json.loads((SKINS/'index.json').read_text())['skins']
    target=SKINS/'variants';target.mkdir(exist_ok=True)
    for kind in TYPES:
        skin=data[kind]
        native=Image.open(ROOT/skin['atlas'].removeprefix('res://')).convert('RGBA')
        assert skin['atlas']==skin['limb_atlas']
        for variant in (1,2):
            out=native.copy(); seen=set()
            for direction,parts in skin['directions'].items():
                for part,info in parts.items():
                    r=tuple(info['independent_rect'])
                    if r in seen:continue
                    seen.add(r)
                    x,y,w,h=r
                    crop=native.crop((x,y,x+w,y+h))
                    out.paste(patch(crop,kind,part,int(direction),variant),(x,y))
            assert np.array_equal(np.array(native.getchannel('A')),np.array(out.getchannel('A')))
            out.save(target/f'{kind}_{variant}.webp',lossless=True, quality=95, method=5, exact=True)
            print(kind, variant, 'regions',len(seen))
if __name__=='__main__':main()
