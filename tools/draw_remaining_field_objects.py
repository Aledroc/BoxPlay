"""Native exterior art for existing fictional game deployable/mission props."""
from pathlib import Path
import gzip,io
from PIL import Image
import cairosvg
R=Path(__file__).resolve().parents[1];A=R/'assets';V=R/'art_source/vector';INK='#20241a'
def P(d,f,s=INK,w=3.0):return f'<path d="{d}" fill="{f}" stroke="{s}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def L(d,c='#d9c596',w=1.8):return P(d,'none',c,w)
def C(x,y,r,f,s=INK,w=3):return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}" stroke="{s}" stroke-width="{w}"/>'
def render(rel,w,h,b):
 p=A/rel;actual=Image.open(p).size;s=f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{b}</svg>';m=V/(rel+'.svgz');m.parent.mkdir(parents=True,exist_ok=True)
 with gzip.open(m,'wt') as f:f.write(s)
 im=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=s.encode(),output_width=actual[0],output_height=actual[1]))).convert('RGBA');im.save(p,optimize=True)
for armed in [False,True]:
 b=P('M10 40 20 24 48 15 79 21 91 35 91 50 80 63 48 72 20 63 10 51Z','#3c4730',INK,4)+P('M10 40 20 24 48 15 79 21 91 35 80 48 50 57 20 49Z','#768052',INK,3)+P('M23 39 34 29 49 25 68 29 79 38 68 45 50 49 32 45Z','#a0a879',INK,2.4)+P('M40 36 50 31 62 35 63 42 51 46 40 42Z','#c76843' if armed else '#8caf60',INK,2.2)+L('M18 36 31 27 M24 53 33 56 M67 57 78 53 M25 40 36 34','#d2c491',2.0)+C(26,45,2,'#d0c493',INK,1)+C(76,38,2,'#d0c493',INK,1)+P('M16 49 21 51 20 58 16 54Z','#252b20')
 render('sprites/objects/mine_armed.png' if armed else 'sprites/objects/mine.png',100,84,b)
# Isolated static artillery emplacement silhouette (mission objective art).
# Preserve original author's silhouette/orientation with a richer angular exterior.
b=P('M58 123 164 112 177 149 96 186 41 207 17 194 24 178Z','#58633d',INK,5)+P('M24 178 47 171 64 183 41 207 17 194Z','#9aa072',INK,3)+P('M102 154 133 165 98 230 72 242 52 229 66 207Z','#4a5536',INK,5)+P('M66 207 84 207 98 230 72 242 52 229Z','#899564',INK,3)+P('M82 84 Q89 67 113 66 Q140 67 147 91 L151 143 84 145Z','#394332',INK,5)+P('M87 86 Q99 69 113 77 Q133 86 135 103 L135 125 90 132Z','#778051',INK,3)+P('M101 99 133 91 185 58 219 37 232 45 231 58 176 91 140 128 111 135Z','#68734a',INK,4.5)+P('M101 99 133 91 185 58 219 37 232 45 142 101 109 111Z','#a6ae7e',INK,2.5)+P('M218 33 233 34 242 43 238 57 224 61 216 50Z','#30392b',INK,4)+P('M109 105 145 94 160 110 155 140 116 151 97 131Z','#53603d',INK,4)+P('M109 105 145 94 160 110 122 121 97 131Z','#8c9866',INK,3)+P('M96 115 119 111 130 127 119 153 89 153 81 135Z','#71794f',INK,4)+L('M103 119 120 117 M145 105 151 109 M149 91 210 52','#dccb9a',2.8)
# Visible wheel and exterior shaded facets, consistent chunky outline.
b+=C(164,165,44,'#292d24',INK,5)+C(164,165,35,'#53594a',INK,4)+C(164,165,27,'#879064',INK,3)+C(164,165,14,'#5d6746',INK,3)+C(164,165,6,'#a8a883',INK,2)+L('M136 142 Q151 126 176 134 M144 183 155 190','#b5b28a',2.5)
for x,y in [(152,152),(176,151),(176,178),(152,177)]:b+=C(x,y,3,'#d8caa0',INK,1)
b+=L('M113 135 l8 -8 M116 141 l8 -8 M119 147 l8 -8','#dccb9a',2.5)
render('missions/props/prop_artillery.png',256,256,b)
print('Replaced both mine states and actual objective emplacement with native reference-style silhouettes')
