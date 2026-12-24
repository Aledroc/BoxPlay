"""Extract intact transparent authored objects from the approved environment sheet.
Usage: python tools/extract_approved_foliage.py path/to/1000070859.png
No resizing, colour change, or reconstruction: the sprites retain source pixels.
"""
from PIL import Image
from pathlib import Path
import sys
root=Path(__file__).resolve().parents[1]; out=root/'assets/missions/foliage'; src=Image.open(sys.argv[1]).convert('RGBA')
boxes={'approved_palm':(0,0,320,350),'approved_bush':(320,0,635,350),'approved_fern':(635,0,960,350),'approved_bamboo':(960,0,1269,350),'approved_stone':(0,350,320,625),'approved_log':(320,350,635,625),'approved_ruin':(635,350,960,625),'approved_crater':(960,350,1269,625),'approved_hut':(0,625,320,930),'approved_bridge':(960,625,1269,930)}
for name,box in boxes.items():
 im=src.crop(box); alpha=im.getchannel('A'); bbox=alpha.point(lambda x:255 if x>=24 else 0).getbbox(); im=im.crop(bbox); pad=Image.new('RGBA',(im.width+8,im.height+8));pad.alpha_composite(im,(4,4));pad.save(out/(name+'.png'),optimize=True)
 print(name,pad.size)
