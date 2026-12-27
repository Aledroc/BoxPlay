"""Original Black Lotus decorative wreck illustration; purely an art projection."""
from pathlib import Path
import math,re
P=Path(__file__).resolve().parents[2]
ink="#171812"
faces=[]
# palette sampled visually from existing olive/tan helicopter artwork
top="#999273"; light="#b9ac8b"; side="#6f7054"; dark="#3d4436"; edge="#545441"
metal="#746854"; cut="#272b25"; glass="#414a42"
def xy(p):
    u,v,z=p
    return (195+.92*(u-v),118+.46*(u+v)-z)
def pts(ps):
    return " ".join(f"{x:.2f},{y:.2f}" for x,y in map(xy,ps))
def poly(ps,fill,stroke=ink,w=1.6):
    faces.append(f'<polygon points="{pts(ps)}" fill="{fill}" stroke="{stroke}" stroke-width="{w}"/>')
def line(ps,color=ink,w=.8):
    faces.append(f'<polyline points="{pts(ps)}" fill="none" stroke="{color}" stroke-width="{w}"/>')
def plane(u0,u1,v0,v1,z,color):
    poly([(u0,v0,z),(u1,v0,z),(u1,v1,z),(u0,v1,z)],color)
faces.append('<g transform="translate(-18 -3)">')
# Detached aft fuselage. Small horizontal stabilizer behind the broken
# body; the dark cut plane is a painterly end cap, not an engineering diagram.
poly([(-106,-6,9),(-79,-29,6),(-73,-25,6),(-86,0,9)],side)
poly([(-105,0,9),(-81,23,5),(-74,20,5),(-87,0,9)],top)
poly([(-110,-5,9),(-86,-10,12),(-66,-12,14),(-63,9,13),(-90,8,8),(-108,4,5)],dark)
poly([(-110,-5,9),(-86,-10,12),(-66,-12,14),(-72,0,19),(-90,0,14),(-108,1,9)],top)
poly([(-90,0,14),(-72,0,19),(-63,9,13),(-90,8,8),(-108,4,5),(-108,1,9)],side)
poly([(-109,0,8),(-110,0,31),(-101,0,38),(-85,0,38),(-78,0,15),(-86,0,12)],side)
poly([(-110,0,31),(-101,0,38),(-85,0,38),(-89,0,32),(-102,0,28),(-109,0,17)],light,ink,1)
line([(-107,0,10),(-95,0,14),(-86,0,15)],"#c3b898",1.3)
poly([(-66,-12,14),(-72,0,19),(-63,9,13),(-63,8,6),(-66,-9,4)],cut)
line([(-67,-10,13),(-73,0,17),(-65,8,12)],"#baa887",1.4)
faces.append("</g>")
# Far wing under the fuselage; bold top plane and thin trailing edge.
far=[(-24,-8,27),(-19,-38,24),(-16,-65,15),(-7,-70,13),(0,-64,12),(7,-67,13),(13,-52,17),(14,-25,25),(19,-9,27)]
poly(far,top,ink,2.1)
poly([(-19,-38,24),(-16,-65,15),(-7,-70,13),(-3,-63,13),(-11,-49,19)],light,"none",0)
poly([(7,-67,13),(13,-52,17),(14,-25,25),(19,-9,27),(19,-9,22),(14,-25,20),(13,-52,12),(7,-67,8)],dark,ink,1.3)
line([(-13,-55,19),(-5,-44,22),(11,-42,20)],edge,1)
line([(-9,-70,13),(-4,-64,12),(1,-68,12),(7,-66,12)],"#bfac85",1.5)
# Far engine nacelle decorative silhouette, closed dark nose and warm top.
poly([(-7,-41,24),(12,-41,24),(21,-36,20),(20,-30,18),(9,-27,20),(-11,-30,23)],side)
poly([(-7,-41,24),(12,-41,24),(20,-36,23),(14,-30,24),(-8,-30,26)],light)
poly([(20,-36,23),(21,-36,20),(20,-30,18),(14,-30,24)],dark)
# Faceted main cabin. The raked cockpit roof and deep dark lower face match
# the approved 8-direction helicopter. The back is visibly torn away.
# cross-section: roof ridge is continuous, visible side has its own facets.
r=[
(-62,11,8,24),(-29,15,7,33),(28,15,5,33),(46,13,5,28),(58,10,5,20),(63,4,6,14)]
def ring(t):
    u,a,b,h=t
    return [(u,0,h),(u,-a*.72,h-3),(u,-a,h-10),(u,-a,b+5),(u,-a*.65,b),(u,a*.65,b),(u,a,b+5),(u,a,h-10),(u,a*.72,h-3)]
rings=list(map(ring,r))
# Draw back face, then longitudinal visible panels with silhouette and discrete seams.
poly(rings[0],cut,ink,2.4)
for j in range(len(rings)-1):
    a,b=rings[j],rings[j+1]
    for k,color in [(1,side),(0,top),(8,light),(7,top),(6,side),(5,dark)]:
        n=(k+1)%9
        poly([a[k],b[k],b[n],a[n]],color,ink,1.1)
# nose cap, with angled panels instead of a pointed triangular nose
poly(rings[-1],dark,ink,1.6)
poly([rings[-1][0],rings[-1][8],rings[-1][7],rings[-1][6],rings[-1][5]],side,ink,1.0)
# outer silhouette: warm roof highlight and dark lower edge, no outline on every tiny paint chip
line([q[0] for q in rings],"#d4c3a0",1.0)
line([q[5] for q in rings],ink,2.1)
line([q[8] for q in rings],"#433e30",.75)
# windows visible on forward roof section; dark edging and muted gray glass.
poly([(31,1,32),(43,1,28),(51,0,23),(47,7,23),(35,9,29)],glass,ink,1.7)
poly([(34,2,31),(42,2,28),(47,3,25),(45,6,25),(36,7,29)],"#8e9685","none",0)
poly([(32,10,29),(44,9,25),(49,11,19),(38,14,21),(32,14,23)],glass,ink,1.5)
poly([(34,11,27),(42,10,25),(45,12,22),(38,13,23)],"#737e71","none",0)
line([(33,13,26),(39,12,23),(37,14,22)],"#d0c3a3",.65)
poly([(31,-1,32),(43,-1,28),(51,0,23),(46,-7,23),(35,-9,29)],"#515c50",ink,1.3)
poly([(34,-2,31),(42,-2,28),(46,-4,25),(36,-7,29)],"#8b9585","none",0)
# Cargo door and oval-ish rectangular window frames on the visible side.
poly([(-49,13,19),(-33,15,22),(-32,15,10),(-49,13,9)],"#32392e",ink,1.3)
line([(-46,13,18),(-35,14,20),(-34,15,11)],"#a49b79",.85)
for u in [-17,1,16]:
    poly([(u,15,23),(u+7,15,23),(u+7,15,18),(u,15,18)],glass,ink,1.2)
    line([(u+1,15,22),(u+5,15,22)],"#909786",.7)
# worn panel and a torn belly edge (decorative)
poly([(-57,12,15),(-50,13,17),(-47,13,12),(-52,12,13),(-50,12,9),(-59,11,10)],metal,"none",0)
line([(-58,12,18),(-51,13,16),(-56,12,12),(-48,13,9)],ink,1)
line([(8,15,10),(19,15,12),(26,15,9)],"#b5a27d",.7)
# More weathered paint, panels pulled away at the rear without a flat
# fracture line. These are loose, hand-painted decorative facets.
poly([(-62,0,24),(-52,0,25),(-55,5,23),(-48,8,22),(-56,10,19),(-62,8,19)],"#706853",ink,.8)
line([(-57,0,24),(-54,5,23),(-59,8,20)],"#b4a17d",1)
poly([(19,6,31),(26,4,32),(29,8,29),(25,10,29),(22,7,30)],"#8d7e63","none",0)
line([(27,12,24),(30,14,22),(25,14,20)],"#635440",.8)
# Front/near wing, broken tip. Its plane is seen from above, projects in
# the same direction as the far wing and has a narrow down-facing facet.
near=[(-23,9,30),(-17,30,27),(-9,48,18),(-4,59,11),(2,54,10),(7,59,10),(10,48,16),(15,30,26),(17,9,30)]
poly(near,top,ink,2.0)
poly([(-23,9,30),(-17,30,27),(-9,48,18),(-4,59,11),(2,54,10),(-1,46,16),(-10,26,27),(-15,9,31)],light,"none",0)
poly([(7,59,10),(10,48,16),(15,30,26),(17,9,30),(17,9,25),(15,30,21),(10,48,11),(7,59,5),(2,54,5)],dark,ink,1.6)
line([(-3,47,18),(6,43,20),(11,34,25)],edge,1.1)
line([(-4,59,11),(2,54,10),(7,59,10)],"#b7a481",1.3)
# near nacelle: dark face, faceted painted body and chipped panels
poly([(-14,28,21),(-11,24,28),(5,24,30),(19,27,24),(23,33,17),(17,39,12),(-2,39,17),(-12,33,19)],side,ink,2)
poly([(-11,24,28),(5,24,30),(19,27,24),(14,34,25),(-3,36,26),(-14,28,21)],light,ink,1)
poly([(14,34,25),(19,27,24),(23,33,17),(17,39,12),(10,37,19)],dark,ink,1.5)
poly([(17,30,23),(21,33,18),(17,37,15),(13,35,20)],"#32362d",ink,1)
line([(-9,26,27),(-1,28,29),(9,29,27)],"#d2c19e",1)
line([(0,38,19),(7,37,20),(9,37,16)],"#413c30",.8)
# Scattered bent decorative blade fragments and chipped paint. The engine
# faces are visibly abandoned, not a pristine aircraft.
poly([(20,33,18),(22,35,17),(25,37,8),(23,38,7),(20,35,15)],"#605a48",ink,1.3)
poly([(20,33,18),(17,31,20),(11,28,21),(11,26,20),(17,29,18)],"#77725d",ink,1.2)
line([(12,27,20),(16,29,19)],"#b2a585",.8)
poly([(-6,48,18),(-1,46,16),(2,51,13),(-2,52,13)],"#82725b","none",0)
line([(-5,48,18),(-2,51,15),(1,50,14)],"#493e30",.95)
poly([(-57,1,1),(-47,-3,3),(-43,2,2),(-48,7,3),(-56,5,1)],dark,ink,1.25)
poly([(-57,1,1),(-47,-3,3),(-43,2,2),(-51,3,4)],metal,ink,.8)
# Crumpled loose sheet and small scattered parts resting on ground, outline
# and facets drawn with the same rule as the native rock/parcel props.
poly([(29,38,1),(39,33,3),(45,40,4),(40,47,2),(31,45,1)],dark,ink,1.5)
poly([(29,38,1),(39,33,3),(45,40,4),(36,41,5)],side,ink,1.1)
line([(35,36,4),(39,39,4),(37,42,4)],"#bcab86",.8)
poly([(-60,-32,0),(-48,-35,2),(-45,-31,2),(-51,-26,1)],side,ink,1.3)
poly([(-57,-32,2),(-49,-34,3),(-46,-31,3)],light,"none",0)
# Safe padded artwork bounds; both game sprites consume the same illustration.
# Outer ink pass: the actual solid silhouette gets the strong ink weight
# of the existing helicopter, without making every interior seam equally thick.
outline=[]
for f in faces:
    if f.startswith("<polygon "):
        outline.append(re.sub(r'fill="[^"]*" stroke="[^"]*" stroke-width="[^"]*"',f'fill="{ink}" stroke="{ink}" stroke-width="3.5"',f))
    elif f.startswith("<g ") or f=="</g>":outline.append(f)
svg='<svg xmlns="http://www.w3.org/2000/svg" width="360" height="240" viewBox="63 23 244 162"><g stroke-linejoin="round" stroke-linecap="round">'+"\n".join(outline+faces)+'</g></svg>'
(P/'assets/missions/wreck_scene.svg').write_text(svg)
