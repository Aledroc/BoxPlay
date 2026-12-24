"""Original hand-authored vector art for fictional inventory/held sprites.
Each icon has its own exterior silhouette, palette and wear marks. This is
strictly visual game art, not a technical or functional representation.
"""
from pathlib import Path
import gzip,io,math,random
from PIL import Image,ImageDraw
import cairosvg
R=Path(__file__).resolve().parents[1];A=R/'assets';V=R/'art_source/vector';INK='#141810';OLIVE='#6a7347';OLIVEL='#a0a879';DARK='#333b2d';STEEL='#444c43';STEELL='#737e6c';WOOD='#875c3e';WOODL='#c49662';CREAM='#e3d3a3';BLACK='#252b25'
def P(d,f,s=INK,w=2.6):return f'<path d="{d}" fill="{f}" stroke="{s}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def L(d,c=CREAM,w=1.6):return P(d,'none',c,w)
def F(d,a,b):return P(d,a)+P(b,STEELL if a in (STEEL,DARK,BLACK) else OLIVEL if a==OLIVE else WOODL,INK,1.8)
def block(x,y,w,h,body=STEEL,top=STEELL,z=4):return P(f'M{x} {y} l{z} -{z} h{w} l-{z} {z}Z',top)+P(f'M{x} {y} h{w} v{h} h-{w}Z',body)+P(f'M{x+w} {y} l{z} -{z} v{h} l-{z} {z}Z',DARK)
def hatch(x,y,n=3,c=CREAM,step=5,sz=6):return ''.join(L(f'M{x+i*step} {y} l{sz} {-sz*.72}',c,1.35) for i in range(n))
def rivets(*xy):return ''.join(P(f'M{x-1.6} {y-2} h3.2 v4 h-3.2Z',CREAM,INK,.75) for x,y in xy)
def stock(d,facet,mat=WOOD):return P(d,mat)+P(facet,WOODL if mat==WOOD else STEELL,INK,1.5)
def grip(x,y,w=16,h=28,mat=WOOD):return P(f'M{x} {y} l{w} 2 -4 {h-4} -{w} 2 -5 -12Z',mat)+hatch(x-1,y+h*.56,2,WOODL if mat==WOOD else STEELL,4,4)
def art(k):
 if k=='m16a1':
  b=stock('M12 37 63 36 84 47 79 58 16 77 10 69Z','M12 37 63 36 82 47 18 46Z',BLACK)+P('M70 36 132 34 150 44 149 61 74 64Z',STEEL)+P('M74 36 132 34 150 44 76 43Z',STEELL)+P('M88 33 97 17 130 17 143 34 134 34 125 24 104 24 99 34Z',BLACK)+P('M145 42 177 40 190 46 184 58 145 61Z',DARK)+P('M145 42 177 40 190 46 150 48Z',OLIVEL)+P('M185 45 211 44 214 48 211 53 184 54Z',BLACK)+P('M102 60 124 59 123 82 109 88 95 83Z',DARK)+grip(78,60,15,23,BLACK)+L('M151 51 h28 M154 56 h21',STEELL,2)+hatch(108,53)+rivets((80,47),(137,53))
 elif k=='m1_carbine':
  b=stock('M12 42 77 38 116 44 159 43 170 53 162 65 113 69 83 63 17 76 10 69Z','M12 42 77 38 116 44 159 43 164 49 83 49 18 50Z')+P('M76 35 123 33 139 43 138 56 84 58 75 49Z',STEEL)+P('M79 35 124 33 139 43 84 42Z',STEELL)+P('M160 46 209 44 214 48 210 54 160 55Z',BLACK)+P('M99 56 114 56 112 74 100 76Z',DARK)+P('M71 60 86 59 86 69 74 73Z',BLACK)+L('M22 57 53 51 M27 64 66 57 M145 49 h14',CREAM,1.6)+hatch(90,49,3,CREAM)+rivets((85,50),(125,49))
 elif k=='ithaca_37':
  b=stock('M9 35 60 36 84 46 82 55 18 80 10 72Z','M9 35 60 36 80 46 17 44Z')+P('M78 32 128 30 142 44 139 61 83 61Z',STEEL)+P('M81 32 128 30 142 44 86 43Z',STEELL)+P('M135 37 210 35 215 39 212 46 139 48Z',BLACK)+P('M136 49 178 46 184 58 178 67 138 68Z',WOOD)+P('M137 49 178 46 184 52 138 55Z',WOODL)+''.join(L(f'M{x} 54 l-2 9','#513d28',2.4) for x in range(143,177,6))+L('M18 45 54 44 M21 63 44 55',CREAM)+hatch(101,53,4,CREAM)+rivets((93,48),(132,50))
 elif k=='m14':
  b=stock('M12 32 67 36 86 45 169 44 183 49 180 65 111 68 97 63 82 62 19 75 9 68Z','M12 32 67 36 86 45 169 44 179 49 80 50 17 42Z')+P('M77 26 148 28 163 39 158 54 84 55Z',STEEL)+P('M77 26 148 28 163 39 83 36Z',STEELL)+P('M108 55 132 53 130 77 108 80 102 73Z',BLACK)+P('M180 43 213 41 216 45 210 52 179 52Z',BLACK)+L('M20 50 51 46 M149 49 l24 -2 M88 33 144 36',CREAM,2)+hatch(88,46,3,CREAM)+rivets((86,41),(145,44))
 elif k=='ak47':
  b=stock('M10 31 64 34 82 46 80 57 20 74 12 70Z','M10 31 64 34 82 46 17 39Z')+P('M76 31 131 28 148 40 147 61 81 64Z',STEEL)+P('M76 31 131 28 148 40 83 42Z',STEELL)+P('M142 39 173 36 184 45 178 62 145 62Z',WOOD)+P('M143 39 173 36 184 45 148 46Z',WOODL)+P('M182 42 212 43 215 48 210 53 180 54Z',BLACK)+P('M106 60 126 60 129 75 118 92 100 92 92 85 109 75Z',DARK)+P('M111 64 120 64 121 76 112 86 103 86 114 74Z',STEELL,INK,1.3)+grip(78,62,18,24,WOOD)+L('M150 51 h23 M150 57 h20 M22 48 57 44',CREAM,1.8)+hatch(89,52,3,CREAM)+rivets((85,46),(139,52))
 elif k=='m3_grease_gun':
  b=L('M79 40 28 38 19 68 62 65 80 51',INK,8)+L('M79 40 28 38 19 68 62 65 80 51',STEELL,3)+P('M69 30 139 30 160 42 159 58 75 61 67 51Z',STEEL)+P('M69 30 139 30 160 42 74 42Z',STEELL)+P('M155 42 190 42 193 48 189 54 156 54Z',DARK)+P('M94 58 113 58 110 86 95 89 91 82Z',BLACK)+grip(75,58,14,24,BLACK)+L('M81 45 h59 M82 51 h47',STEELL,2)+hatch(117,51,3,CREAM,4,5)+rivets((80,51),(145,48))
 elif k=='tunnel_rat':
  b=stock('M25 35 72 35 87 49 79 61 28 76 20 62Z','M25 35 72 35 87 49 27 44Z')+P('M75 31 130 29 148 43 146 63 79 63Z',STEEL)+P('M75 31 130 29 148 43 83 43Z',STEELL)+P('M143 36 177 34 187 42 185 54 150 56Z',BLACK)+P('M147 52 169 51 179 59 174 68 145 67Z',WOOD)+P('M148 52 169 51 179 59 149 58Z',WOODL)+L('M153 57 l-2 7 M160 57 l-2 7 M166 57 l-2 7',INK,2.1)+hatch(93,52,4)+rivets((83,47),(138,49))
 elif k=='xm177':
  b=P('M20 37 64 38 81 46 79 59 39 67 24 62Z',BLACK)+P('M20 37 64 38 81 46 31 46Z',STEELL)+L('M30 54 67 51',CREAM,2)+P('M73 33 134 32 146 43 143 63 77 63Z',STEEL)+P('M73 33 134 32 146 43 80 42Z',STEELL)+P('M89 33 99 19 125 20 135 33 127 33 121 26 104 26 99 33Z',DARK)+P('M140 42 180 40 187 46 180 58 143 61Z',OLIVE)+P('M140 42 180 40 187 46 146 48Z',OLIVEL)+P('M181 45 199 43 207 47 199 54 181 54Z',BLACK)+P('M107 62 126 62 119 83 104 86 100 80Z',BLACK)+grip(78,63,14,23,BLACK)+hatch(149,55,3,CREAM)+rivets((81,48),(139,51))
 elif k=='m21':
  b=stock('M11 38 70 40 90 45 169 42 183 50 175 66 92 68 80 64 19 82 10 72Z','M11 38 70 40 90 45 169 42 183 50 84 51 18 46Z')+P('M77 33 144 32 159 41 155 57 84 59Z',STEEL)+P('M77 33 144 32 159 41 82 42Z',STEELL)+P('M173 40 211 38 215 43 210 50 176 50Z',BLACK)+P('M96 57 117 57 115 77 103 80 94 74Z',BLACK)+P('M77 23 84 13 140 13 152 18 152 29 142 33 83 31 76 27Z',DARK)+P('M83 13 140 13 152 18 85 20Z',STEELL)+P('M141 16 151 19 151 28 141 31Z','#778e83')+L('M93 23 h40 M90 29 h46',CREAM,2)+L('M22 52 55 47 M148 53 h22',WOODL,2)+hatch(119,49,3)+rivets((87,50),(149,49))
 elif k=='crossbow':
  b=stock('M14 37 77 35 120 44 130 55 83 62 19 78 11 67Z','M14 37 77 35 120 44 23 48Z')+P('M76 32 151 31 168 41 167 56 80 58Z',STEEL)+P('M76 32 151 31 168 41 82 41Z',STEELL)+P('M136 47 Q149 21 164 10 L175 12 171 30 155 48 176 69 185 88 173 93 155 72 137 52Z',WOOD)+P('M164 10 175 12 171 30 155 48 145 43Z',WOODL)+L('M174 15 116 48 177 89',CREAM,2.0)+P('M137 44 204 44 215 48 204 52 137 52Z',DARK)+grip(86,57,17,26,WOOD)+L('M86 46 h59',CREAM,2)+hatch(24,56,4,WOODL)+rivets((89,48),(155,42))
 elif k=='m1911':
  b=P('M51 25 147 25 155 35 150 52 58 54 48 46Z',STEEL)+P('M51 25 147 25 155 35 59 34Z',STEELL)+P('M57 53 102 53 94 87 65 94 50 80Z',WOOD)+P('M57 53 102 53 96 65 61 67Z',WOODL)+P('M102 54 132 52 127 70 107 73 102 65Z',DARK)+L('M68 68 84 65 M65 75 81 72 M64 81 79 78',CREAM,1.8)+L('M76 38 h66',CREAM,1.8)+hatch(60,46,3,STEELL,5,5)+rivets((65,61),(91,75))
 elif k=='sw_model_10':
  b=P('M48 33 97 27 125 36 126 57 99 68 50 58Z',STEEL)+P('M48 33 97 27 125 36 54 40Z',STEELL)+P('M118 36 178 35 185 43 178 55 124 57Z',BLACK)+P('M60 59 98 62 86 91 58 95 48 80Z',WOOD)+P('M60 59 98 62 93 72 58 72Z',WOODL)+P('M83 36 109 36 119 47 109 61 84 61 77 49Z',DARK)+L('M87 41 v13 M99 39 v16 M109 42 v11',STEELL,2.2)+L('M126 42 h47 M61 77 81 72',CREAM,2)+rivets((57,70),(109,49))
 elif k=='flare_gun':
  b=P('M52 24 118 22 137 32 137 51 54 56 48 42Z','#9b6c3e')+P('M52 24 118 22 137 32 59 34Z','#c89762')+P('M130 24 164 25 177 35 175 55 135 58Z',DARK)+P('M130 24 164 25 177 35 138 34Z',STEELL)+P('M56 56 100 56 90 91 62 94 50 81Z',WOOD)+P('M56 56 100 56 95 67 58 67Z',WOODL)+P('M102 56 130 55 124 72 106 75Z',DARK)+hatch(63,77,3,CREAM)+L('M65 39 h49 M143 39 h24',CREAM,2)+rivets((59,64),(124,43))
 elif k=='blooper_m79':
  b=stock('M17 39 69 34 88 44 83 63 23 78 13 69Z','M17 39 69 34 88 44 23 46Z')+P('M74 30 139 26 161 39 161 58 79 64Z',STEEL)+P('M74 30 139 26 161 39 82 41Z',STEELL)+P('M149 27 188 28 202 38 201 57 160 61Z',DARK)+P('M149 27 188 28 202 38 160 39Z',STEELL)+grip(80,62,18,25,WOOD)+L('M87 41 h49 M168 45 h24',CREAM,2)+hatch(34,56,4,WOODL)+rivets((90,51),(146,47))
 elif k=='m60':
  b=stock('M12 35 65 38 85 48 81 62 19 77 10 68Z','M12 35 65 38 85 48 18 46Z',OLIVE)+P('M76 29 146 25 166 38 164 63 81 66Z',STEEL)+P('M76 29 146 25 166 38 84 41Z',STEELL)+P('M164 40 199 38 213 44 213 52 163 58Z',BLACK)+P('M98 64 139 60 151 70 146 91 100 94 90 85Z',OLIVE)+P('M98 64 139 60 151 70 104 74Z',OLIVEL)+P('M151 70 146 91 133 92 137 72Z',DARK)+grip(78,65,15,24,BLACK)+L('M89 46 h56 M106 81 139 78 M103 86 137 83',CREAM,2)+hatch(119,56,4)+rivets((90,50),(157,49),(112,76))
 elif k=='m79_thumper':
  b=stock('M10 28 70 30 94 43 91 61 21 83 10 74Z','M10 28 70 30 94 43 20 40Z')+P('M82 28 157 27 176 37 177 61 89 65Z',STEEL)+P('M82 28 157 27 176 37 90 40Z',STEELL)+P('M167 29 194 29 207 40 205 61 175 65Z',DARK)+P('M167 29 194 29 207 40 176 41Z',STEELL)+P('M88 65 108 64 104 84 91 88Z',WOOD)+L('M99 45 h60 M23 51 63 45 M173 47 h23',CREAM,2.2)+hatch(111,55,4)+rivets((94,50),(160,51))
 elif k in ('m67_recoilless','m72_law'):
  if k=='m67_recoilless':
   b=P('M13 24 188 22 209 36 209 62 192 76 15 77 6 65 6 38Z',OLIVE)+P('M13 24 188 22 209 36 18 39 6 38Z',OLIVEL)+P('M190 24 209 36 209 62 192 76 181 64 181 37Z',DARK)+P('M7 39 18 35 18 68 7 65Z',BLACK)+P('M46 35 58 35 58 73 46 75Z',DARK)+P('M153 35 167 35 167 73 153 75Z',DARK)+P('M90 74 110 72 108 90 90 92Z',BLACK)+L('M68 45 h64 M70 53 h58',CREAM,2.0)+hatch(73,65,5,CREAM)+rivets((30,46),(174,54))
  else:
   b=P('M32 34 181 29 199 39 198 61 181 69 32 72 21 61 21 44Z','#97955d')+P('M32 34 181 29 199 39 38 45 21 44Z','#c3bd85')+P('M21 39 39 36 39 71 21 70Z',DARK)+P('M172 31 191 31 202 40 201 63 191 69 172 69Z',OLIVE)+P('M72 40 145 38 145 65 72 67Z',OLIVE)+P('M84 43 130 42 130 56 83 57Z',CREAM,INK,1.4)+L('M91 46 h32 M91 50 h27',DARK,1.4)+hatch(44,59,3,CREAM)+rivets((59,46),(162,51))
 elif k=='flamethrower_m2a1':
  b=P('M21 21 48 16 61 26 61 81 47 92 21 85 14 72 14 30Z',OLIVE)+P('M21 21 48 16 61 26 23 34 14 30Z',OLIVEL)+P('M59 21 85 16 98 26 98 81 84 92 59 85 53 72 53 30Z',OLIVE)+P('M59 21 85 16 98 26 61 34 53 30Z',OLIVEL)+P('M14 43 98 39 98 50 14 54Z',DARK)+P('M14 67 98 65 98 75 14 78Z',DARK)+L('M40 89 Q96 104 118 51',INK,8)+L('M40 89 Q96 104 118 51',CREAM,2)+P('M105 37 171 37 193 45 193 59 107 60Z',STEEL)+P('M105 37 171 37 193 45 111 45Z',STEELL)+P('M190 42 207 43 212 48 207 55 190 55Z','#a99059')+grip(118,58,15,23,BLACK)+hatch(29,66,3,CREAM)+rivets((64,45),(163,50))
 elif k=='m26':
  b=P('M90 16 127 16 149 37 152 66 132 88 93 90 70 67 67 40Z',OLIVE)+P('M90 16 127 16 149 37 113 43 70 40Z',OLIVEL)+P('M113 43 149 37 152 66 132 88 113 85Z',DARK)+P('M92 7 129 7 136 16 129 27 91 26 86 16Z',STEEL)+P('M92 7 129 7 136 16 94 16Z',STEELL)+L('M137 10 q20 10 9 22 M87 48 105 53 M83 57 102 62 M91 72 107 77',CREAM,2)+rivets((100,14))
 elif k in ('m18_smoke','m34_wp'):
  band='#86a4a4' if k=='m18_smoke' else '#d5b66d';b=P('M79 22 124 13 146 27 146 79 125 93 79 80Z',OLIVE)+P('M79 22 124 13 146 27 102 38Z',OLIVEL)+P('M102 38 146 27 146 79 125 93 102 82Z',DARK)+P('M79 47 102 61 146 49 146 61 102 73 79 59Z',band)+P('M96 7 128 5 140 14 134 26 99 29 89 18Z',STEEL)+P('M96 7 128 5 140 14 102 19Z',STEELL)+L('M139 13 q18 8 8 20 M84 33 100 41 M85 69 99 77',CREAM,2)+hatch(106,81,3)
 elif k=='claymore':
  b=P('M38 31 164 26 184 38 179 70 52 84 36 67Z',OLIVE)+P('M38 31 164 26 184 38 52 44Z',OLIVEL)+P('M52 44 184 38 179 70 52 84Z',DARK)+P('M58 48 174 43 170 65 59 76Z',OLIVE)+L('M65 55 165 49 M66 60 163 54',CREAM,2)+P('M58 78 68 91 84 91 72 77Z',STEEL)+P('M159 73 168 88 180 88 175 71Z',STEEL)+hatch(78,66,4,CREAM)+rivets((65,52),(166,49))
 elif k=='dynamite':
  b=''
  for x,y in [(69,28),(91,20),(113,25),(136,19)]:
   b+=P(f'M{x} {y} l15 -8 12 9 0 57 -13 8 -14 -7Z','#995346')+P(f'M{x} {y} l15 -8 12 9 -15 7Z','#bf7a59')+L(f'M{x+5} {y+12} v38','#d59570',2)
  b+=P('M68 49 163 41 166 60 68 69Z',DARK)+L('M72 53 155 46 M71 63 156 56',CREAM,2)+L('M125 20 Q134 5 150 7 Q158 12 153 17',INK,4)+L('M125 20 Q134 5 150 7',CREAM,1.4)
 else:raise KeyError(k)
 r=random.Random(sum((i+1)*ord(c) for i,c in enumerate(k)));wear=''
 for i in range(110):
  x=r.uniform(12,212);y=r.uniform(14,90);w=r.uniform(1.0,3.8);h=r.uniform(.6,1.8);f=CREAM if i%3 else INK
  wear+=P(f'M{x:.1f} {y:.1f} l{w:.1f} {-h:.1f} {w*.6:.1f} {h*.4:.1f} {-w*.7:.1f} {h:.1f}Z',f,'none',0)
 # Low-contrast individual surface wear enriches the facets at enlarged
 # inventory scale but stays unobtrusive in the little held sprite.
 return f'<svg xmlns="http://www.w3.org/2000/svg" width="440" height="200" viewBox="0 0 220 100"><defs><clipPath id="silhouette">{b}</clipPath></defs>{b}<g clip-path="url(#silhouette)" opacity=".17">{wear}</g></svg>'
def render(s,sz):
 im=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=s.encode()))).convert('RGBA');im=im.crop(im.getchannel('A').getbbox());sc=min(sz[0]*.94/im.width,sz[1]*.90/im.height);im=im.resize((max(1,round(im.width*sc)),max(1,round(im.height*sc))),Image.Resampling.LANCZOS);out=Image.new('RGBA',sz);out.alpha_composite(im,((sz[0]-im.width)//2,(sz[1]-im.height)//2));return out
keys=['m16a1','m1_carbine','ithaca_37','m14','ak47','m3_grease_gun','tunnel_rat','xm177','m21','crossbow','m1911','sw_model_10','blooper_m79','flare_gun','m26','m18_smoke','m34_wp','claymore','dynamite','m60','flamethrower_m2a1','m79_thumper','m67_recoilless','m72_law']
aliases={'pistol':'m1911','shotgun':'ithaca_37','uzi':'m3_grease_gun','m79':'m79_thumper','m67':'m67_recoilless','rocket':'m72_law','grenade':'m26','mine':'claymore'}
for k in keys+list(aliases):
 s=art(aliases.get(k,k))
 for folder,sz in [('held_hd',(220,100)),('sprites',(64,32)),('icons',(512,256))]:
  rel=f'weapons/{folder}/{k}.png';p=A/rel;render(s,sz).save(p,optimize=True)
  if folder=='held_hd':
   m=V/(rel+'.svgz');m.parent.mkdir(parents=True,exist_ok=True)
   with gzip.open(m,'wt') as f:f.write(s)
 for rel in [f'ui/weapons/{k}.png',f'sprites/hud/icon_{k}.png']:
  p=A/rel
  if p.exists():render(s,Image.open(p).size).save(p,optimize=True)
print(len(keys),'individually illustrated catalog items plus',len(aliases),'legacy sprite aliases')
# Actual game textures on a contact sheet, not a concept composite.
out=Image.new('RGB',(1400,1050),'#29342a');d=ImageDraw.Draw(out)
for i,k in enumerate(keys):
 im=Image.open(A/f'weapons/icons/{k}.png').convert('RGBA');im.thumbnail((214,112));x=(i%5)*280+33;y=(i//5)*208+14;out.paste(im,(x,y),im);d.text((x,y+125),k,fill='#e8cc8d')
out.save(R.parent/'BoxPlay-24-equipment-vector-art.png')
