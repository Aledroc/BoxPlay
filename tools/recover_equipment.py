"""Detailed stylized fictional game-equipment drawings, not functional models."""
from pathlib import Path
import math,io,gzip
from PIL import Image
import cairosvg,vtracer,numpy as np
ROOT=Path(__file__).resolve().parents[1]; A=ROOT/'assets'; V=ROOT/'art_source/vector'; V.mkdir(parents=True,exist_ok=True)
INK='#161a13';STEEL='#434940';TOP='#777d66';OLIVE='#646945';WOOD='#875c39';WOODTOP='#b78d59';CREAM='#d7cea2'
def S(d,f,s=INK,w=3.0):return f'<path d="{d}" fill="{f}" stroke="{s}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def L(d,c=CREAM,w=1.6):return S(d,'none',c,w)
def box(x,y,w,h,c=STEEL,t=TOP,side='#30372d',b=4):
 return S(f'M{x} {y} l{b} -{b} h{w} l-{b} {b}Z',t)+S(f'M{x} {y} h{w} v{h} h-{w}Z',c)+S(f'M{x+w} {y} l{b} -{b} v{h} l-{b} {b}Z',side)
def svg(parts):return '<svg xmlns="http://www.w3.org/2000/svg" width="220" height="100" viewBox="0 0 220 100">'+''.join(parts)+'</svg>'
def rifle(k):
 # Visual-only proportions and silhouettes: each differs in stock, length,
 # colored furniture, casing and decorative highlights.
 data={'ak47':(15,86,138,197,WOOD,'curve'),'m14':(12,75,151,204,WOOD,'straight'),'m16a1':(15,76,151,205,STEEL,'angled'),'m1_carbine':(20,88,143,194,WOODTOP,'short'),'m21':(13,86,153,210,WOOD,'scope'),'xm177':(25,91,144,184,STEEL,'compact'),'m60':(11,70,152,207,OLIVE,'heavy'),'m3_grease_gun':(30,93,136,170,STEEL,'wire'),'uzi':(34,90,135,166,STEEL,'smg'),'ithaca_37':(10,79,158,209,WOOD,'pump'),'shotgun':(12,82,150,200,WOOD,'pump'),'tunnel_rat':(38,89,140,158,STEEL,'cut'),'crossbow':(15,85,155,205,WOOD,'cross')}
 x,stock,body,end,col,mode=data[k];p=[]
 if mode=='wire':p += [L(f'M{stock} 39 {x} 39 {x} 74 {stock-12} 57',INK,7),L(f'M{stock} 39 {x} 39 {x} 74 {stock-12} 57',TOP,2)]
 elif mode in ('smg','cut'):p += [box(x,42,stock-x+4,11)]
 else:
  p += [S(f'M{x} 35 {stock+5} 37 {stock+7} 53 {x+35} 66 {x+4} 80Z',col),S(f'M{x} 35 {x+4} 80 {x+12} 75 {x+12} 39Z','#393728'),L(f'M{x+17} 43 {stock-8} 44',WOODTOP if col==WOOD else CREAM,2.2)]
  for i in range(3):p += [L(f'M{x+13+i*5} {56+i*3} l13 -6',WOODTOP if col==WOOD else TOP,1.3)]
 p += [box(stock,37,body-stock,24,STEEL,TOP,'#252b24',5),L(f'M{stock+6} 43 {body-6} 43',CREAM,2.2)]
 p += [S(f'M{stock+1} 55 {stock+17} 57 {stock+8} 78 {stock-4} 80Z','#35382c'),L(f'M{stock+7} 61 l-5 10',TOP)]
 if mode=='curve':
  p += [S(f'M{stock+24} 58 {stock+45} 58 {stock+44} 76 {stock+30} 87 {stock+13} 82 {stock+29} 70Z','#514333'),L(f'M{stock+30} 64 {stock+37} 70 {stock+24} 79',WOODTOP)]
 elif mode=='heavy':
  p += [box(stock+16,60,35,26,OLIVE,'#a5a374','#3e412f'),L(f'M{stock+21} 67 h23 m-23 6 h23',CREAM)]
 elif mode not in ('pump','cross','cut'):
  length=16 if mode in ('short','straight','scope') else 24
  p += [S(f'M{stock+17} 57 {stock+32} 57 {stock+27} {57+length} {stock+14} {55+length}Z','#252b25'),L(f'M{stock+22} 62 l-2 {length-8}',TOP)]
 if mode in ('pump','curve','scope','short','straight','cross'):
  p += [box(body-9,43,max(6,(end-body)*.52),16,WOOD,WOODTOP,'#55432a',3)]
  for j in range(5):p += [L(f'M{body-2+4*j} 47 v9','#553c28',1.8)]
 else:
  p += [box(body-5,39,max(5,(end-body)*.49),17)]
  for j in range(3):p += [L(f'M{body+3+j*5} 42 v9','#22271e',1.8)]
 start=body+max(4,(end-body)*.48)
 p += [box(start,42,max(5,end-start),8,'#2b3029','#82856c','#181c16',3)]
 # Art-only bolts, edges, hatches and color details enrich every silhouette.
 for xx in (stock+7,body-10):
  p += [S(f'M{xx} 48 l4 -1 1 4 -4 1Z','#a7aa8f',INK,1.1)]
 for i in range(3):p += [L(f'M{stock+12+i*4} 53 l4 -4',CREAM,1.0)]
 if mode=='scope':p += [box(stock-2,23,body-stock-1,10,'#343c32'),box(stock-5,21,12,14),box(body-10,21,15,14),L(f'M{stock+8} 25 h{body-stock-23}',CREAM,1.6)]
 elif mode=='angled':p += [S(f'M{stock+3} 35 {stock+14} 19 {body-7} 19 {body+1} 35 {body-12} 35 {body-16} 26 {stock+16} 26 {stock+13} 35Z',STEEL)]
 elif mode=='cross':p += [S(f'M{body+4} 48 {body+12} 10 {body+23} 6 {body+21} 47 {body+29} 93 {body+17} 91Z',WOOD),L(f'M{body+19} 11 {stock+9} 49 {body+22} 88',CREAM,1.3)]
 elif mode=='heavy':p += [S(f'M{body+20} 54 {body+27} 85 {body+12} 85 {body+14} 54Z',STEEL),S(f'M{body+20} 54 {body+47} 83 {body+37} 86 {body+14} 58Z',STEEL)]
 else:p += [box(body-6,32,8,7)]
 return svg(p)
def pistol(k):
 mode,c,g,Ln={'pistol':('auto',STEEL,WOOD,80),'m1911':('auto','#55594f',WOODTOP,88),'sw_model_10':('revolver',STEEL,WOOD,96),'flare_gun':('flare','#a27140','#57432e',68)}[k]
 p=[S('M65 48 109 53 94 87 70 88 64 72Z',g),L('M72 59 92 62 M72 66 91 69 M71 73 87 76',WOODTOP,2),S('M95 48 120 51 115 69 98 72 104 61 95 60Z',STEEL)]
 if mode=='revolver':p += [box(85,29,44,28,c),box(130,33,Ln-32,14),L('M100 36 v17 M113 36 v17',CREAM,2)]
 else:
  p += [box(55,24,Ln,28,c),L(f'M85 31 h{Ln-38}',CREAM,2.2)]
  for j in range(4):p += [L(f'M{62+j*6} 29 v13',INK,2)]
  if mode=='flare':p += [box(55+Ln-15,22,18,31,'#b17f45')]
 p += [box(55+Ln-8,18,11,6),S('M69 51 75 50 75 55 69 56Z',TOP,INK,1)]
 return svg(p)
def tube(k):
 p=[]
 if k in ('m79','m79_thumper','blooper_m79'):
  p += [S('M18 45 93 38 107 49 90 65 22 77Z',WOOD),L('M30 49 84 47',WOODTOP,2),box(81,31,96,31),box(171,28,21,36),S('M97 60 112 57 118 74 105 82Z',WOOD)]
 elif k=='flamethrower_m2a1':
  p += [box(18,30,37,48,OLIVE),box(57,43,103,19),box(161,39,35,26,'#71634c'),S('M52 56 70 57 70 81 53 80Z',STEEL),L('M37 33 37 75',CREAM,2),L('M35 76 Q47 92 83 63',INK,4)]
 elif k=='railgun':
  p += [box(15,40,44,22),box(58,28,110,38,'#383f39'),box(165,36,40,21),S('M78 64 99 64 84 87 68 84Z',STEEL),L('M73 40 h75 M73 46 h50','#b3c18a',3),L('M58 31 69 20 141 20 151 29',INK,4)]
 else:
  n=133 if k=='m72_law' else 166;x=42 if n==133 else 18;col='#727346' if k=='m72_law' else '#555d47'
  p += [box(x,32,n,34,col,TOP,'#242b21',7),box(x-4,28,16,42,'#424935'),box(x+n-8,28,18,42,'#343c30'),L(f'M{x+24} 41 h{n-45}',CREAM,2.7),S(f'M{x+48} 66 {x+68} 66 {x+60} 84 {x+45} 84Z',STEEL),box(x+58,24,24,8)]
  p += [S(f'M{x+n*.50} 42 h21 v14 h-21Z','#b7a56f',INK,2),L(f'M{x+n*.50+4} 46 h11 M{x+n*.50+4} 50 h11','#4b4937',1.3)]
 return svg(p)
def object_art(k):
 if k in ('mine','claymore'):
  if k=='mine':p=[S('M55 32 102 20 151 33 174 51 157 76 103 85 48 70 38 50Z',OLIVE),S('M48 43 103 27 151 38 163 50 151 61 103 74 49 60Z','#9a9b70'),S('M83 47 103 40 127 48 115 58 93 62Z','#464d36')]
  else:p=[S('M42 34 174 27 177 66 47 79Z',OLIVE),S('M42 34 59 44 175 39 174 27Z','#8a9165'),L('M68 50 152 43',CREAM,2),S('M55 77 63 92 75 92 71 75Z',STEEL),S('M153 70 162 89 173 87 166 68Z',STEEL)]
 elif k in ('grenade','m26','m34_wp','m18_smoke'):
  cyl=k in ('m34_wp','m18_smoke')
  p=[S('M75 26 108 15 139 27 151 48 144 77 110 91 75 79 65 52Z' if not cyl else 'M77 23 119 15 142 30 142 80 114 92 77 78Z',OLIVE),S('M91 15 112 11 124 19 124 31 103 34 90 24Z',STEEL),L('M123 18 143 11 152 24 141 34',CREAM,3)]
  p += [S('M78 44 142 36 142 48 78 57Z','#d4be6c' if k=='m34_wp' else '#81969a')] if cyl else [L('M73 50 107 62 146 48 M84 31 103 44 136 32 M107 62 V86 M103 44 107 62',TOP,3)]
 elif k=='dynamite':
  p=[S(f'M{x} 28 {x+15} 20 {x+25} 28 {x+25} 77 {x+12} 88 {x} 79Z','#944b36') for x in (74,102,130)]+[S('M73 45 155 37 155 55 73 63Z',STEEL),L('M113 20 119 7 135 6 140 14',CREAM,3)]
 elif k=='barrel':p=[S('M66 31 110 13 154 30 154 77 110 91 66 76Z','#a26538'),S('M66 31 110 13 154 30 110 47Z','#bf955d'),S('M110 47 154 30 154 77 110 91Z','#755033'),L('M66 51 110 66 154 50 M66 68 110 83 154 68',INK,4)]
 else:p=[S('M37 37 144 13 184 35 184 78 79 92 37 70Z','#77775d'),S('M37 37 144 13 184 35 79 58Z','#a8a589'),S('M79 58 184 35 184 78 79 92Z','#5c6048'),L('M89 66 174 48 M89 80 174 62 M118 57 118 73 M149 52 149 68',INK,2.5)]
 return svg(p)
def master(s,rel):
 path=V/(rel+'.svgz');path.parent.mkdir(parents=True,exist_ok=True)
 with gzip.open(path,'wt',compresslevel=9) as f:f.write(s)
def raster(s,sz):
 raw=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=s.encode(),output_width=440,output_height=200))).convert('RGBA');raw=raw.crop(raw.getchannel('A').getbbox())
 raw.thumbnail((int(sz[0]*.91),int(sz[1]*.83)),Image.Resampling.LANCZOS)
 out=Image.new('RGBA',sz);out.alpha_composite(raw,((sz[0]-raw.width)//2,(sz[1]-raw.height)//2));return out
def main():
 groups={**{k:rifle for k in ('ak47','m14','m16a1','m1_carbine','m21','xm177','m60','m3_grease_gun','uzi','ithaca_37','shotgun','tunnel_rat','crossbow')},**{k:pistol for k in ('pistol','m1911','sw_model_10','flare_gun')},**{k:tube for k in ('rocket','m72_law','m67_recoilless','blooper_m79','m79_thumper','flamethrower_m2a1','railgun','m79','m67')},**{k:object_art for k in ('mine','claymore','grenade','m26','m34_wp','m18_smoke','dynamite','barrel','fake_wall')}}
 for key,fn in groups.items():
  s=fn(key)
  for sub,sz in [('held_hd',(220,100)),('sprites',(64,32)),('icons',(512,256))]:
   rel=f'weapons/{sub}/{key}.png';p=A/rel;p.parent.mkdir(parents=True,exist_ok=True);raster(s,sz).save(p,optimize=True)
   if sub=='held_hd':master(s,rel)
 for name in ('pistol','shotgun','uzi','rocket','railgun','grenade','mine','barrel'):
  p=A/f'ui/weapons/{name}.png'
  if p.exists():raster(groups[name](name),Image.open(p).size).save(p,optimize=True)
 # Recover the exact previously delivered detail-rich category icon drawings.
 src=Image.open(ROOT.parent/'recovered_art/BoxPlay-stratagem-symbols-v3.png').convert('RGBA')
 names=['ac47_spooky','agent_orange','artillery_105','b52','barricade_sandbags','bird_dog','extraction','flak_m69','flamethrower_m2a1','flare','furry_mech','jeep_m151','m60','m67','m79','napalm_f4','prc25','reinforce','resupply','trophy_dog_tag','trophy_radio_part','trophy_secret_map','turret_flamer','turret_m2','turret_m60','turret_mortar','turret_rocket']
 for i,key in enumerate(names):
  x=(i%6)*160;y=(i//6)*158
  im=src.crop((x+17,y+2,x+141,y+126))
  arr=np.array(im);cfg=vtracer.Config(filter_speckle=2,color_precision=6,layer_difference=15,corner_threshold=55,length_threshold=2.0,path_precision=3)
  s=vtracer.convert_pixels(arr.tobytes(),im.width,im.height,cfg);rel=f'stratagems/{key}.png';p=A/rel
  size=Image.open(p).size if p.exists() else (256,256)
  Image.open(io.BytesIO(cairosvg.svg2png(bytestring=s.encode(),output_width=size[0],output_height=size[1]))).save(p,optimize=True);master(s,rel)
 print(len(groups),'equipment,',len(names),'stratagem icons')
if __name__=='__main__':main()
