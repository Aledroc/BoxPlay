import gzip, pathlib, xml.etree.ElementTree as ET, collections, io
from PIL import Image
import numpy as np
import cairosvg
R=pathlib.Path('.')
for k in ['m14','m1911','m3_grease_gun','m60','sw_model_10']:
 p=R/'art_source/vector/weapons/held_hd'/f'{k}.png.svgz'
 svg=gzip.open(p,'rt').read()
 root=ET.fromstring(svg)
 paths=[x for x in root.iter() if x.tag.rsplit('}',1)[-1]=='path']
 fills=collections.Counter(x.attrib.get('fill','(default)') for x in paths)
 strokes=collections.Counter((x.attrib.get('stroke','(default)'),x.attrib.get('stroke-width','(default)')) for x in paths)
 print('NATIVE_MASTER',k,'root=',root.attrib,'chars=',len(svg),'paths=',len(paths),'fills=',fills.most_common(14),'strokes=',strokes.most_common(12),'clip=',sum(x.tag.endswith('clipPath') for x in root.iter()),'opacity=',collections.Counter(x.attrib.get('opacity','') for x in root.iter()).most_common(5))
 print('NATIVE_MASTER_HEADER',k,svg[:160].replace('\n',' '))
 im=Image.open(R/'assets/weapons/held_hd'/f'{k}.png').convert('RGBA')
 arr=np.array(im);flat=arr[arr[:,:,3]>220][:,:3];freq=collections.Counter(map(tuple,flat)).most_common(10)
 print('NATIVE_PNG',k,'canvas=',im.size,'bounds=',im.getchannel('A').getbbox(),'palette=',freq)
