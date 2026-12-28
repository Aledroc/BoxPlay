"""Black Lotus civilian NPC art, R2. Native SVG in the existing modular atlas.
Eight authored/projected views, existing bone pivots and cell boundaries untouched.
The working outfits, hair, facial features, and materials are intentionally
character-specific, not variations of a single military vest.
"""
from pathlib import Path
import math
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", NS)
T = lambda name: f"{{{NS}}}{name}"
INK = "#151810"
# skin front, skin shadow, skin lit; hair dark, lit; shirt front, shadow, lit;
# accent and accent shadow; facial shape, clothing, width (head)
DESIGNS = {
    "oyster_counter": ("#d5a878","#93613e","#e8bb88","#55584d","#aaa99a","#64704f","#393e2e","#89906b","#bba77a","#766447","bald","bar",1.01),
    "oyster_ripple": ("#d7a674","#a16a49","#edc39a","#292d25","#56614c","#58796b","#32483d","#80988a","#c0784e","#784c39","tied","translator",.92),
    "oyster_filing": ("#edc197","#b87e5c","#f5d6b0","#514133","#9b7958","#727d7b","#3e4c4a","#b1b8ab","#c6c1a8","#827c65","bob","archive",.94),
    "oyster_seam": ("#d3a675","#956546","#e7c696","#50473a","#8d7756","#917050","#4c3b2c","#bda17b","#626c48","#3d4530","cap","mechanic",1.00),
    "camp_ember": ("#d3a675","#956546","#e7c696","#515245","#8f9180","#a28b62","#625139","#c4ac79","#a35a3d","#773c2b","bandana","guide",1.02),
    "camp_signal": ("#d7a674","#a16a49","#edc39a","#36392c","#727556","#657753","#354735","#99a283","#c3ae77","#796d4c","headset","radio",.91),
    "camp_store": ("#edc197","#b87e5c","#f5d6b0","#6d5f49","#a69a77","#738282","#414e4c","#a3aaa0","#c1a06b","#846640","flatcap","store",1.03),
}

def polygon(g, pts, fill, width=1.5, stroke=INK):
    ET.SubElement(g,T("polygon"),{"points":" ".join(f"{x:.2f},{y:.2f}" for x,y in pts),"fill":fill,
        "stroke":stroke,"stroke-width":str(width),"stroke-linejoin":"round"})
def line(g, pts, fill, width=1.2):
    ET.SubElement(g,T("polyline"),{"points":" ".join(f"{x:.2f},{y:.2f}" for x,y in pts),"fill":"none",
        "stroke":fill,"stroke-width":str(width),"stroke-linejoin":"round","stroke-linecap":"round"})
def deepest(g):
    while len(g) and all(ch.tag==T("g") for ch in g):
        g=g[0]
    return g
def clear(g):
    for ch in list(g):g.remove(ch)
class Plane:
    def __init__(self,l,r,height):
        self.l=l;self.r=r;self.h=height
    def point(self,uv):
        u,v=uv
        return (self.l[0]+(self.r[0]-self.l[0])*u,self.l[1]+(self.r[1]-self.l[1])*u+self.h*v)
    def poly(self,g,uv,fill,w=1.5,stroke=INK):polygon(g,[self.point(p) for p in uv],fill,w,stroke)
    def line(self,g,uv,fill,w=1.2):line(g,[self.point(p) for p in uv],fill,w)
    def rect(self,g,x,y,w,h,fill,sw=1.3,stroke=INK):self.poly(g,[(x,y),(x+w,y),(x+w,y+h),(x,y+h)],fill,sw,stroke)
    def ellipse(self,g,x,y,rx,ry,fill="none",w=1.6,stroke=INK):
        self.poly(g,[(x+rx*math.cos(i*math.tau/8),y+ry*math.sin(i*math.tau/8)) for i in range(8)],fill,w,stroke)

def head(g,d,design):
    skin,shade,lit,hair,glint,_,_,_,acc,acc_dark,style,_,width=design
    clear(g)
    g=ET.SubElement(g,T("g"),{"transform":f"scale({width} 1)"})
    straight=d in (2,6)
    rear=d>=5
    split=17 if d in (0,4) else -5
    if straight:
        face=Plane((-28,-53),(28,-53),50)
        side=None
        top=[(-28,-53),(-22,-61),(22,-61),(28,-53)]
    else:
        face=Plane((split,-36),(30,-49),40)
        side=Plane((-30,-48),(split,-36),40)
        top=[(-30,-48),(4,-62),(30,-49),(split,-36)]
    # A tied-back bun changes the silhouette in profile as well as color.
    # It is on the far/back side and is covered naturally by the face.
    if style=="tied" and side:
        polygon(g,[(-34,-37),(-29,-42),(-21,-37),(-20,-20),(-26,-13),(-34,-18)],hair,2.1)
        line(g,[(-33,-32),(-30,-28),(-30,-21)],glint,1.3)
    # Keep the Black Lotus sculpted-ink planes; the shallow jaw facet and
    # actual hair shape differ between the characters.
    if side:
        side.poly(g,[(0,0),(1,0),(1,1),(0,1)],shade,2.4)
        side.poly(g,[(0,.40),(.2,.48),(.27,.96),(0,1)],skin,0,"none")
    face.poly(g,[(0,0),(1,0),(1,.87),(.91,1),(.09,1),(0,.88)],shade if rear else skin,2.5)
    face.poly(g,[(.05,.60),(.22,.67),(.29,.91),(.11,.96),(.02,.85)],shade,0,"none")
    if not rear:face.poly(g,[(.50,.38),(.91,.34),(.88,.61),(.62,.67)],lit,0,"none")
    polygon(g,top,lit if style=="bald" else hair,2.3)
    if style=="bald":
        polygon(g,[top[0],top[1],(top[1][0]+5,top[1][1]+2),(top[0][0]+7,top[0][1]+2)],"#b6ab8e",0,"none")
        face.poly(g,[(0,0),(.18,.02),(.16,.25),(.08,.47),(0,.43)],hair,1.3)
        face.poly(g,[(.79,0),(1,0),(1,.43),(.91,.5),(.86,.23)],hair,1.3)
        if side:side.poly(g,[(0,0),(1,0),(1,.3),(.77,.37),(.45,.25),(.15,.43),(0,.4)],hair,1.4)
        if rear:face.poly(g,[(0,.18),(.20,.25),(.36,.43),(.7,.43),(1,.19),(1,.78),(.80,.91),(.22,.92),(0,.75)],hair,1.6)
    elif style in ("cap","flatcap"):
        brim=.26 if style=="cap" else .23
        col=acc if style=="cap" else "#a18a62"
        dark=acc_dark if style=="cap" else "#69553c"
        polygon(g,top,col,2.4)
        polygon(g,[top[0],top[1],top[2],(top[2][0]-4,top[2][1]+2),(top[1][0],top[1][1]+3)],"#c3b58a",0,"none")
        face.poly(g,[(0,0),(1,0),(1,brim),(.79,brim+.07),(.2,brim+.06),(0,brim)],col,1.7)
        face.line(g,[(.14,.11),(.65,.12),(.85,.09)],dark,1.25)
        if side:side.poly(g,[(0,0),(1,0),(1,.24),(.2,.3),(0,.24)],dark,1.55)
        if not rear:
            face.poly(g,[(.02,brim),(.98,brim),(.99,brim+.07),(.76,brim+.14),(.02,brim+.10)],dark,1.8)
        else:
            face.poly(g,[(0,.27),(1,.27),(1,.65),(.88,.81),(.66,.84),(.36,.79),(.16,.84),(0,.70)],hair,1.3)
            face.line(g,[(.12,.42),(.47,.37),(.80,.41)],glint,1.2)
            face.rect(g,.37,.22,.26,.08,dark)
            face.rect(g,.46,.23,.09,.055,"#c4b38a",.8)
    elif style=="bandana":
        # Cloth head tie follows the surface, with a folded knot on the back.
        polygon(g,top,acc,2.4)
        for surface in [side,face]:
            if surface:
                surface.poly(g,[(0,0),(1,0),(1,.31),(.68,.27),(.40,.33),(0,.27)],acc_dark,1.6)
                surface.line(g,[(.04,.12),(.40,.18),(.72,.12),(.96,.16)],"#d39565",1.5)
        if rear:
            face.poly(g,[(0,.29),(1,.29),(1,.67),(.84,.80),(.60,.78),(.33,.86),(.14,.81),(0,.68)],hair,1.4)
            face.line(g,[(.17,.54),(.43,.47),(.75,.51)],glint,1.2)
            face.poly(g,[(.42,.27),(.58,.29),(.62,.45),(.51,.51),(.36,.40)],acc,1.7)
    else:
        # Distinct swept hair, bob and short radio-operator fringe.
        fringes={
            "tied":[(0,0),(1,0),(1,.36),(.86,.42),(.76,.18),(.47,.25),(.27,.16),(.12,.43),(0,.44)],
            "bob":[(0,0),(1,0),(1,.52),(.86,.58),(.75,.20),(.56,.28),(.28,.29),(.16,.54),(0,.60)],
            "headset":[(0,0),(1,0),(1,.30),(.82,.34),(.60,.17),(.28,.32),(0,.34)],
        }
        face.poly(g,fringes[style] if not rear else [(0,0),(1,0),(1,.74),(.89,.88),(.58,.81),(.31,.9),(0,.8)],hair,1.8)
        if side:
            end=.90 if style in ("bob","tied") else .50
            side.poly(g,[(0,0),(1,0),(1,.4),(.77,end),(.50,end-.04),(.24,end),(0,.55)],hair,1.6)
            side.line(g,[(.08,.12),(.38,.20),(.58,.13)],glint,1.4)
        face.line(g,[(.10,.09),(.30,.13),(.62,.06)],glint,1.5)
        if style=="tied" and rear:
            face.poly(g,[(.23,.54),(.43,.44),(.69,.51),(.80,.71),(.68,.90),(.38,.94),(.20,.77)],hair,2.0)
            face.line(g,[(.30,.60),(.46,.51),(.66,.59)],glint,1.5)
            face.poly(g,[(.32,.81),(.68,.83),(.66,.91),(.34,.91)],acc,1.05)
    if side:
        side.poly(g,[(.64,.52),(.77,.49),(.82,.61),(.78,.76),(.65,.74)],skin,1.4)
        side.line(g,[(.68,.56),(.75,.59),(.72,.68)],shade,1.4)
    if not rear:
        eyes=[.28,.72] if straight or split<0 else [.60]
        for x in eyes:
            eye_width=.13 if len(eyes)==2 else .25
            eye_h=.17 if style in ("counter","bald","bandana") else .18
            face.poly(g,[(x-eye_width/2,.53),(x+eye_width/2,.54),(x+eye_width/2,.53+eye_h),(x-eye_width/2,.53+eye_h)],INK,.5,"none")
            # Deliberately different brow/eye silhouettes.
            face.line(g,[(x-eye_width*.75,.47),(x+eye_width*.68,.45 if style in ("bald","bandana","cap") else .49)],hair,1.5)
        nose_x=.5 if len(eyes)==2 else .67
        face.poly(g,[(nose_x-.045,.62),(nose_x+.07,.72),(nose_x-.04,.75)],shade,.65,"none")
        if style=="bandana":
            face.poly(g,[(.04,.72),(.21,.78),(.35,.76),(.5,.79),(.68,.76),(.88,.71),(.97,.87),(.83,1),(.17,1),(.03,.87)],hair,1.5)
            face.line(g,[(.18,.88),(.34,.94),(.48,.91)],glint,1.4)
            face.line(g,[(.62,.90),(.8,.84)],glint,1.1)
        elif style in ("bald","flatcap"):
            face.poly(g,[(.20,.79),(.4,.74),(.5,.77),(.6,.74),(.80,.79),(.74,.85),(.53,.82),(.32,.85)],hair,1.2)
            if style=="bald":
                face.line(g,[(.12,.73),(.16,.77)],shade,1.2)
                face.line(g,[(.82,.73),(.78,.78)],shade,1.2)
        elif style=="cap":
            face.poly(g,[(.05,.81),(.22,.86),(.45,.88),(.70,.85),(.96,.79),(.9,.94),(.75,.99),(.20,.99)],"#8d755a",.8,"none")
            face.line(g,[(.33,.81),(.65,.82)],"#5b4431",1.4)
        else:
            face.line(g,[(nose_x-.15,.83),(nose_x,.845),(nose_x+.15,.81)],"#744936",1.35)
        if style in ("bob","flatcap"):
            for x in eyes:
                rx=.19 if len(eyes)==2 else .30
                if style=="bob":face.rect(g,x-rx,.48,rx*2,.27,"none",1.5,"#393e36")
                else:face.ellipse(g,x,.61,rx,.15,"none",1.65,"#39392f")
                face.line(g,[(x-rx*.7,.50),(x,.50)],"#e5d7af",.8)
            if len(eyes)==2:face.line(g,[(.46,.60),(.54,.60)],"#343a31",1.4)
            if side:side.line(g,[(.73,.54),(.99,.53)],"#343a31",1.5)
    if style=="headset":
        # Compact non-military headset, padded ear cup and short microphone.
        surface=side if side else face
        x=.73 if side else .10
        surface.rect(g,x-.09,.35,.21,.38,"#343b32",1.8)
        surface.rect(g,x-.055,.40,.12,.27,"#81866a",1.0)
        surface.line(g,[(x,.35),(x-.04,.12),(max(.02,x-.28),.04)],"#424b3c",2.0)
        if not rear:
            if side:
                surface.line(g,[(x+.10,.67),(.98,.77)],"#2e362b",1.8)
                face.line(g,[(.02,.77),(.32,.80)],"#2e362b",1.8)
                face.rect(g,.29,.77,.13,.06,"#363c32",.5)
            else:face.line(g,[(.16,.68),(.24,.81),(.37,.82)],"#2e362b",1.8)

def torso(g,d,design):
    skin,_,lit,_,_,shirt,shadow,highlight,accent,adark,_,role,_=design
    clear(g)
    straight=d in (2,6);rear=d>=5
    split=12 if d in (0,4) else -4
    if straight:
        face=Plane((-29,0),(29,0),54);side=None
        top=[(-29,0),(-14,-5),(0,-1),(14,-5),(29,0),(25,7),(0,9),(-25,7)]
    else:
        w=24 if d in (0,4) else 30
        face=Plane((split,9),(w,1),45)
        side=Plane((-w,1),(split,9),45)
        top=[(-w,1),(-13,-5),(0,-2),(14,-5),(w,1),(split,9)]
    if side:
        side.poly(g,[(0,0),(1,0),(1,1),(.05,1)],shadow,2.3)
        side.poly(g,[(.05,.08),(.20,.16),(.25,.87),(.07,.96)],shirt,0,"none")
    face.poly(g,[(0,0),(1,0),(.95,1),(.05,1)],shirt,2.5)
    face.poly(g,[(.05,.11),(.20,.15),(.22,.92),(.07,.96)],shadow,0,"none")
    polygon(g,top,highlight,1.7)
    polygon(g,[(-7,-1),(6,-2),(8,1),(0,5),(-6,3)],skin,1.2)
    if side:
        side.line(g,[(.02,.82),(.26,.86),(.92,.9)],highlight,1)
        if role=="guide":side.poly(g,[(0,0),(1,0),(1,.22),(0,.22)],accent,1.2)
        if role in ("bar","store"):side.poly(g,[(.10,.61),(.91,.63),(.91,.72),(.10,.71)],adark,1.1)
        if role in ("radio","translator"):side.poly(g,[(.12,.04),(.25,.07),(.88,.60),(.76,.66)],adark,1.2)
    if rear:
        face.line(g,[(.08,.23),(.5,.28),(.92,.23)],shadow,1.7)
        if role in ("bar","store"):
            face.poly(g,[(.15,.04),(.25,.03),(.84,.72),(.73,.79)],accent,1.35)
            face.poly(g,[(.78,.04),(.88,.06),(.26,.79),(.15,.72)],adark,1.2)
            face.rect(g,.05,.79,.90,.09,accent,1.5)
        elif role in ("translator","radio"):
            face.poly(g,[(.18,.02),(.30,.04),(.88,.79),(.74,.81)],adark,1.8)
            face.poly(g,[(.58,.65),(.88,.63),(.93,.88),(.62,.90)],accent,1.8)
        elif role=="guide":
            face.poly(g,[(0,0),(1,0),(.85,.22),(.15,.22)],accent,1.4)
        elif role=="mechanic":
            face.poly(g,[(.1,.10),(.9,.10),(.79,.25),(.2,.25)],highlight,1.4)
            face.rect(g,.52,.57,.23,.22,shadow,1.4)
            face.line(g,[(.57,.65),(.72,.65)],highlight,1.0)
        else:
            face.line(g,[(.5,.28),(.52,.92)],shadow,1.35)
        return
    # Open collar and native shaded seams; all detail lies on the actual
    # near/front plane in profile and three-quarter views.
    face.poly(g,[(.04,.01),(.40,.02),(.5,.30),(.21,.20)],highlight,1.3)
    face.poly(g,[(.58,.02),(.96,.01),(.81,.21),(.5,.30)],shadow,1.3)
    if role in ("bar","store"):
        for dx in (.16,.72):
            face.poly(g,[(dx,.06),(dx+.10,.07),(dx+.10,.44),(dx,.44)],adark,1.25)
        face.poly(g,[(.16,.30),(.82,.30),(.91,.94),(.09,.94)],accent,1.8)
        face.poly(g,[(.16,.34),(.28,.36),(.23,.91),(.10,.92)],adark,0,"none")
        face.poly(g,[(.25,.63),(.76,.63),(.73,.84),(.27,.84)],adark,1.4)
        face.line(g,[(.28,.66),(.73,.66)],"#e4cc97",1.4)
        if role=="bar":
            face.rect(g,.36,.48,.30,.08,"#e1cc9e",1.0)
            face.line(g,[(.42,.51),(.58,.51)],adark,1.1)
        else:
            face.line(g,[(.49,.66),(.50,.83)],"#e4cc97",1.3)
            face.poly(g,[(.64,.46),(.70,.44),(.70,.64),(.65,.66)],"#ded2a6",1.1)
    elif role=="guide":
        face.poly(g,[(.06,.02),(.92,.02),(.80,.24),(.51,.27),(.40,.51),(.29,.43),(.20,.25)],accent,1.65)
        face.line(g,[(.16,.10),(.56,.18),(.83,.10)],"#dc9f70",1.5)
        face.poly(g,[(.68,.43),(.92,.43),(.88,.65),(.68,.67)],highlight,1.2)
        face.line(g,[(.71,.46),(.89,.46)],shadow,1.1)
        face.line(g,[(.52,.32),(.54,.94)],shadow,1.6)
    elif role in ("translator","radio"):
        face.line(g,[(.50,.28),(.5,.91)],shadow,1.6)
        face.poly(g,[(.10,.06),(.23,.07),(.86,.70),(.75,.79)],adark,1.7)
        face.line(g,[(.16,.09),(.80,.72)],accent,1.45)
        face.poly(g,[(.58,.65),(.90,.64),(.90,.90),(.62,.92)],accent,1.6)
        face.poly(g,[(.58,.65),(.90,.64),(.85,.73),(.62,.74)],adark,1.1)
        if role=="radio":
            face.rect(g,.62,.49,.25,.23,"#424b35",1.4)
            face.rect(g,.66,.53,.17,.07,"#b8bf88",.7)
            face.line(g,[(.75,.49),(.70,.36),(.37,.28),(.24,.11)],"#34382b",1.7)
        else:
            face.poly(g,[(.64,.41),(.84,.41),(.82,.53),(.67,.54)],"#b9af7a",1.1)
    elif role=="archive":
        face.line(g,[(.5,.30),(.53,.96)],shadow,1.5)
        face.poly(g,[(.60,.39),(.88,.39),(.88,.66),(.61,.67)],shadow,1.2)
        face.poly(g,[(.65,.34),(.82,.35),(.82,.48),(.65,.49)],"#d4ceb4",1.2)
        face.line(g,[(.69,.39),(.78,.40)],"#6c6555",.85)
        face.rect(g,.82,.29,.05,.25,"#b28054",.8)
        face.rect(g,.15,.41,.26,.16,accent,1.25)
        face.line(g,[(.19,.45),(.36,.45)],shadow,1.0)
    else:
        face.line(g,[(.5,.28),(.54,.93)],shadow,1.6)
        for x in (.12,.63):
            face.poly(g,[(x,.39),(x+.25,.38),(x+.25,.68),(x,.69)],highlight,1.4)
            face.poly(g,[(x,.39),(x+.25,.38),(x+.22,.47),(x+.02,.47)],shadow,1.2)
        face.poly(g,[(.62,.70),(.89,.72),(.84,.92),(.62,.90)],adark,1.35)
        face.line(g,[(.73,.71),(.72,.90)],accent,1.1)
        face.line(g,[(.17,.73),(.29,.88),(.38,.84)],"#d5b892",1.2)
    if role not in ("bar","store"):
        for t in (.37,.58,.82):
            face.ellipse(g,.52,t,.025,.02,highlight,.4,"none")

def limbs(g,part,design):
    skin,shade,lit,_,_,shirt,shadow,highlight,acc,adark,_,role,_=design
    if part.startswith("upper_arm"):
        # Remove uniform armour/chevrons: tailored loose sleeves.
        for ch in list(g)[3:]:g.remove(ch)
        for ch,col in zip(g,(shirt,shadow,highlight)):ch.set("fill",col)
        line(g,[(-4,10),(0,16),(8,14)],highlight,1.1)
        line(g,[(-5,25),(2,26),(8,22)],shadow,1.4)
        if role in ("guide","mechanic"):
            polygon(g,[(-3,12),(6,11),(6,20),(-3,20)],acc,1.0)
            line(g,[(-2,14),(4,13)],highlight,.8)
    elif part.startswith("forearm"):
        for ch in list(g)[2:]:g.remove(ch)
        for ch,col in zip(g,(shirt,shadow)):ch.set("fill",col)
        if role in ("bar","mechanic","store"):
            polygon(g,[(-11,14),(-3,18),(9,14),(7,25),(-3,29),(-10,24)],skin,1.4)
            polygon(g,[(-11,14),(-3,18),(-3,29),(-10,24)],shade,.9)
            polygon(g,[(-10,10),(-3,14),(9,10),(9,15),(-3,20),(-11,15)],highlight,1.5)
        else:
            polygon(g,[(-10,19),(-3,23),(8,19),(7,25),(-3,29),(-10,24)],shadow,1.1)
            line(g,[(-3,23),(7,20)],highlight,1.15)
    elif part.startswith(("thigh","shin")):
        # Plain cloth rather than knee armour; keep the exact original
        # first three faceted silhouettes and draw restrained seam.
        for ch in list(g)[3:]:g.remove(ch)
        line(g,[(-2,9),(-2,16),(-1,23)],"#928069",.95)
        if part.startswith("shin"):
            line(g,[(-2,23),(7,19)],"#34372a",1.2)
if __name__=="__main__":
    for key,design in DESIGNS.items():
        path=ROOT/"assets/lobby"/("camp_npcs" if key.startswith("camp_") else "blue_oyster_npcs")/(key+".svg")
        root=ET.parse(path).getroot()
        for cell in root:
            name=cell.get("id","")
            if not name.startswith("d") or "_" not in name:continue
            prefix,part=name.split("_",1);d=int(prefix[1:]);g=deepest(cell)
            if part=="head":
                # When regenerated, remove the previous local width group
                # before generating into the authored pivot transform.
                if g is not cell and g.get("transform","").startswith("scale(") and g.get("transform")!="scale(-1 1)":
                    for parent in cell.iter():
                        if g in list(parent):g=parent;break
                head(g,d,design)
            elif part=="torso":torso(g,d,design)
            else:limbs(g,part,design)
        ET.ElementTree(root).write(path,encoding="unicode",xml_declaration=False)
        print(key,"8 views, new head and garment art")
