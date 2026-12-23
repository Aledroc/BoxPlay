"""Build the Boykisser player atlas on GIJOE's existing animation layout.

Run from the checkout with Python 3 + Pillow:
    python3 tools/generate_boykisser_skin.py
All drawings are original procedural game art. No game mechanics are changed.
"""
from pathlib import Path
from math import cos, sin, pi
import re
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets" / "characters"
S = 3
INK = "#302e3a"
FUR = "#f7f5ff"
SHADE = "#cec8dc"
HIGHLIGHT = "#ffffff"
PINK = "#ef9bbd"
PINK_DARK = "#b95e86"
GEAR = "#5a526d"
GEAR_LIGHT = "#8b819b"
BOOT = "#484452"
METAL = "#535666"

class Art:
    def __init__(self):
        self.image = Image.new("RGBA", (160*S, 160*S))
        self.d = ImageDraw.Draw(self.image)

    def xy(self, p):
        return tuple(round(v*S) for v in p)

    def poly(self, pts, fill, outline=INK):
        p = [self.xy(v) for v in pts]
        self.d.polygon(p, fill=fill)
        if outline:
            self.d.line(p+[p[0]], fill=outline, width=S, joint="curve")

    def ellipse(self, cx, cy, rx, ry, fill, outline=INK, width=1.2):
        self.d.ellipse(self.xy((cx-rx,cy-ry,cx+rx,cy+ry)), fill=fill,
                       outline=outline, width=max(1, round(width*S)))

    def rect(self, x, y, w, h, fill, outline=INK, radius=2):
        self.d.rounded_rectangle(self.xy((x,y,x+w,y+h)), radius=round(radius*S),
                                 fill=fill, outline=outline, width=S)

    def line(self, pts, fill, width=2):
        self.d.line([self.xy(p) for p in pts], fill=fill,
                    width=max(1,round(width*S)), joint="curve")

    def limb(self, pts, fill, width=11, outline=INK):
        self.line(pts, outline, width+2)
        for x,y in pts:
            self.ellipse(x,y,(width+2)/2,(width+2)/2,outline,None)
        self.line(pts,fill,width)
        for x,y in pts:
            self.ellipse(x,y,width/2,width/2,fill,None)


def heart(a, x, y, fill=PINK):
    a.ellipse(x-2,y-1,2.4,2.4,fill,None)
    a.ellipse(x+2,y-1,2.4,2.4,fill,None)
    a.poly([(x-4,y),(x+4,y),(x,y+5)],fill,None)


def draw_character(prefix, state, direction, phase):
    a = Art()
    fx, fy = cos(direction*pi/4), sin(direction*pi/4)
    if abs(fx) < .02: fx = 0
    if abs(fy) < .02: fy = 0
    side = abs(fx) > .9
    back = fy < -.2
    # Walk cycle mirrors the existing atlas' repeated frames.
    stride = (0, 3, 5, 3, 0, -3, -5, -3)[phase % 8] if state == "walk" else 0
    bob = -abs(stride)*.35
    cx, ground = 80, 139
    body_width = 28 if side else 34
    tx = cx+fx*3
    ty = ground-65+bob
    # Plush curved tail follows the opposite side of the silhouette.
    tail_dir = -1 if fx >= 0 else 1
    tail = [(tx+tail_dir*8,ty+32),(tx+tail_dir*20,ty+38),
            (tx+tail_dir*28,ty+30+stride*.25),(tx+tail_dir*27,ty+20+stride*.25)]
    a.limb(tail, SHADE, 9)
    a.limb(tail[1:], FUR, 6, SHADE)
    # Paws and short limbs: preserve a readable classic Boxhead silhouette.
    for sign in (-1,1):
        x=tx+sign*7
        foot_x=x + fx*stride*sign
        foot_y=ground - 5 + fy*stride*sign*.4
        a.limb([(x,ty+29),(x+fx*stride*sign*.5,ground-19),(foot_x,foot_y-3)],SHADE if sign==-1 else FUR,9)
        a.ellipse(foot_x,foot_y,7,5,BOOT)
        a.line([(foot_x-3,foot_y+1),(foot_x+3,foot_y+1)],GEAR_LIGHT,1)
    # Far foreleg before vest and head.
    hands=(tx+fx*21,ty+11+fy*13)
    a.limb([(tx-body_width*.35,ty+10),hands],SHADE,9)
    a.rect(tx-body_width/2,ty,body_width,34,GEAR,radius=6)
    a.rect(tx-body_width/2+3,ty+4,body_width-6,23,FUR if not back else GEAR_LIGHT,radius=4)
    a.rect(tx-body_width/2+1,ty+26,body_width-2,7,BOOT,radius=2)
    a.rect(tx-3,ty+26,6,6,PINK_DARK,radius=1)
    if not back:
        heart(a,tx,ty+12)
    else:
        a.rect(tx-8,ty+5,16,19,GEAR,radius=3)
        heart(a,tx,ty+10)
    # Large fluffy white cat head, pink inner ears, asymmetrical fur tufts.
    hx = tx+fx*3
    hy = ty-21
    hw=18 if not side else 15
    for sign in (-1,1):
        ex=hx+sign*(hw-7)
        a.poly([(ex-sign*8,hy-8),(ex+sign*4,hy-29),(ex+sign*12,hy-7)],SHADE if back else FUR)
        if not back:
            a.poly([(ex-sign*3,hy-10),(ex+sign*4,hy-23),(ex+sign*7,hy-10)],PINK,None)
    a.ellipse(hx,hy,hw,19,FUR)
    a.poly([(hx-hw+3,hy+1),(hx-hw-5,hy+5),(hx-hw+3,hy+9),(hx-hw-2,hy+13),(hx-hw+9,hy+14)],FUR)
    a.poly([(hx+hw-3,hy+1),(hx+hw+5,hy+5),(hx+hw-3,hy+9),(hx+hw+2,hy+13),(hx+hw-9,hy+14)],FUR)
    a.poly([(hx-7,hy-12),(hx-9,hy-22),(hx,hy-17),(hx+5,hy-23),(hx+10,hy-12)],FUR,None)
    a.line([(hx-7,hy-12),(hx-9,hy-22),(hx,hy-17),(hx+5,hy-23),(hx+10,hy-12)],INK,1)
    if back:
        a.line([(hx-9,hy+3),(hx-3,hy+7),(hx+4,hy+4)],SHADE,1.5)
        if abs(fx)>.2:
            a.ellipse(hx+fx*13,hy+2,3,4,PINK,None)
    elif side:
        sx=1 if fx>0 else -1
        a.ellipse(hx+sx*6,hy-2,3.8,5.5,INK,None)
        a.ellipse(hx+sx*5,hy-3.5,1.1,1.6,HIGHLIGHT,None)
        a.ellipse(hx+sx*11,hy+6,3.8,2.2,PINK,None)
        a.ellipse(hx+sx*15,hy+4,5.6,4.2,FUR)
        a.ellipse(hx+sx*19,hy+3,1.8,1.5,INK,None)
        a.line([(hx+sx*10,hy+9),(hx+sx*14,hy+11),(hx+sx*18,hy+8)],INK,1.6)
    else:
        shift=fx*5
        for sign in (-1,1):
            ex=hx+shift+sign*6
            a.ellipse(ex,hy-2,3.5,5.8,INK,None)
            a.ellipse(ex-1,hy-4,1.1,1.8,HIGHLIGHT,None)
            a.ellipse(hx+shift+sign*12,hy+6,4.3,2.5,PINK,None)
            for k in (-1,1):
                a.line([(hx+shift+sign*12+k*2,hy+4),(hx+shift+sign*12+k*2-1,hy+7)],PINK_DARK,.8)
        a.poly([(hx+shift-2,hy+5),(hx+shift+2,hy+5),(hx+shift,hy+7)],PINK_DARK,None)
        # Characteristic mischievous :3 smile, bold enough for gameplay scale.
        a.line([(hx+shift,hy+7),(hx+shift-2,hy+10),(hx+shift-6,hy+10),(hx+shift-9,hy+7)],INK,1.7)
        a.line([(hx+shift,hy+7),(hx+shift+2,hy+10),(hx+shift+6,hy+10),(hx+shift+9,hy+7)],INK,1.7)
    a.rect(hx-9,hy+18,18,5,PINK_DARK,radius=2)
    a.ellipse(hx+fx*4,hy+22,3,3,"#f7d38c")
    # Keep the existing game's stylized carried-item silhouettes, not mechanics.
    length={"handgun":17,"shotgun":32,"uzi":19,"rocket":34,"railgun":31}.get(prefix)
    if length:
        end=(hands[0]+fx*length,hands[1]+fy*length)
        a.limb([hands,end],METAL,6)
        a.line([hands,(hands[0]+fx*length*.76,hands[1]+fy*length*.76)],GEAR_LIGHT,2)
    a.limb([(tx+body_width*.35,ty+9),hands],FUR,9)
    a.ellipse(*hands,5.5,5,FUR)
    a.line([(hands[0]-2,hands[1]+1),(hands[0]+2,hands[1]+1)],PINK_DARK,1.1)
    return a.image


def main():
    source_text=(ASSETS/"gijoe_frames.tres").read_text()
    source=Image.open(ASSETS/"gijoe_sheet.png").convert("RGBA")
    regions={name:tuple(map(int,values.split(", "))) for name,values in re.findall(
        r'\[sub_resource type="AtlasTexture" id="([^"]+)"\]\natlas = .*?\nregion = Rect2\(([^)]+)\)',source_text)}
    animations=re.findall(r'"frames": \[(.*?)\],\n"loop": .*?\n"name": &"(.*?)",',source_text,re.S)
    assert regions and animations
    atlas=Image.new("RGBA",source.size)
    drawn=set()
    contact=[]
    for frames,name in animations:
        parts=name.split("_")
        ids=re.findall(r'SubResource\("([^"]+)"\)',frames)
        dead=parts[0] in ("dead","dying")
        direction=int(parts[-1])*(2 if dead else 1)
        prefix=parts[0] if len(parts)==3 else ""
        state=parts[-2]
        for j,key in enumerate(ids):
            if key in drawn: continue
            drawn.add(key)
            x,y,w,h=regions[key]
            bbox=source.crop((x,y,x+w,y+h)).getbbox()
            assert bbox, (name,key)
            pose=draw_character(prefix,state,direction,j)
            if dead:
                angle = 90 if state=="dead" else (j/max(1,len(ids)-1))*90
                if direction in (4,6): angle=-angle
                pose=pose.rotate(angle,resample=Image.Resampling.BICUBIC,expand=True)
            sprite=pose.crop(pose.getbbox())
            bw,bh=bbox[2]-bbox[0],bbox[3]-bbox[1]
            factor=min(bh/sprite.height,(w-4)/sprite.width)
            if dead: factor=min(factor,bw/sprite.width)
            nw,nh=max(1,round(sprite.width*factor)),max(1,round(sprite.height*factor))
            sprite=sprite.resize((nw,nh),Image.Resampling.LANCZOS)
            dx=max(1,min(w-nw-1,round((bbox[0]+bbox[2]-nw)/2)))
            dy=max(1,min(h-nh-1,bbox[3]-nh))
            atlas.alpha_composite(sprite,(x+dx,y+dy))
            if name.startswith("handgun_stand_"): contact.append((name,atlas.crop((x,y,x+w,y+h))))
    assert len(drawn)==len(regions),(len(drawn),len(regions))
    atlas.save(ASSETS/"boykisser_sheet.png",optimize=True)
    (ASSETS/"boykisser_frames.tres").write_text(source_text.replace("gijoe_sheet.png","boykisser_sheet.png"))
    preview=Image.new("RGB",(4*180,2*190),"#333846")
    pd=ImageDraw.Draw(preview)
    for i,(name,cell) in enumerate(contact):
        x,y=(i%4)*180,(i//4)*190
        preview.paste(cell,(x+10,y),cell)
        pd.text((x+10,y+165),name,fill="white")
    preview.save(ROOT.parent/"boykisser-preview.png")
    print(f"Generated {len(drawn)} unique cells across {len(animations)} animations.")

if __name__=="__main__":
    main()
