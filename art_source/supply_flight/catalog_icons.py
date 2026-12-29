#!/usr/bin/env python3
"""Native blue equipment catalogue tiles; intentionally not world props.
Bold original flat pictograms use the existing Black Lotus category frame.
"""
from pathlib import Path
R=Path(__file__).resolve().parents[2]
OUT=R/'assets/stratagems/catalog'
OUT.mkdir(exist_ok=True)
INK='#1b211a'; GOLD='#e8cc8d'; LIGHT='#f3dfaa'; SHADE='#ae9359'; BLUE='#294754'
def p(d,fill=GOLD,w=4):
    return f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def circle(x,y,r,fill=GOLD,w=4):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="{INK}" stroke-width="{w}"/>'
def line(d,fill=LIGHT,w=4):
    return f'<path d="{d}" fill="none" stroke="{fill}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def tile(body):
    return '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">\n'+p('M13 5H115L123 13V115L115 123H13L5 115V13Z',BLUE,8)+'<path d="M15 13H113L115 15V112L112 115H15L13 112V15Z" fill="none" stroke="#548ba0" stroke-width="2.2"/><path d="M13 12H36L28 17H16Z M115 116H95L103 110H115Z" fill="#80bbd6"/>'+body+'\n</svg>\n'
def pack(mark):
    return p('M38 31 44 24H84L90 31V39H38Z',LIGHT)+p('M32 44 39 37H89L96 44 93 98 85 105H43L35 98Z',SHADE)+p('M40 43H88V61L79 67H49L40 61Z')+p('M43 69H85V96H43Z',LIGHT,3)+mark
plus=p('M59 72H69V79H77V88H69V95H59V88H51V79H59Z','#ac5943',1.8)
icons={
'pack_supply':pack(p('M50 74H78V92H50Z',SHADE,2.4)+line('M52 80H76 M52 86H76',LIGHT,3)),
'pack_medical':pack(plus),
'pack_repair':pack(p('M49 89 63 75 60 69 67 67 76 74 75 82 68 84 54 95Z','#735b3e',2.4)),
'pack_survey':pack(p('M64 70 77 83 64 96 51 83Z','#638d88',2.4)+p('M64 74 68 83 64 92 60 83Z',LIGHT,1.3)),
'pack_courier':pack(p('M52 70H68L76 78V95H52Z',GOLD,2.4)+line('M56 82H71 M56 88H71',INK,2.8)),
'pack_screen':pack(p('M49 73 64 70 79 73 77 84 71 93 64 97 57 93 51 84Z','#789083',2.4)+line('M56 81 63 87 73 79',LIGHT,3)),
'field_lantern':p('M45 39V30L53 22H76L83 30V39Z',SHADE)+p('M39 39H89L96 48 89 53H39L32 48Z')+p('M44 53H84L88 91H40Z',LIGHT)+p('M43 55H51L48 91H40Z',SHADE,3)+p('M77 55H85L88 91H80Z',SHADE,3)+p('M37 91H91L96 103H32Z'),
'field_lure':p('M40 74H88V103H40Z',SHADE)+p('M37 66 44 48 58 45 74 30 88 34 96 47 94 58 77 72 56 77Z')+p('M74 30 91 37 97 48 93 58 82 60 76 50Z',LIGHT)+line('M100 28 107 21 M104 40 113 37',LIGHT,4),
'field_lotus':p('M36 83 64 69 92 83V100H36Z',SHADE)+p('M64 85 44 70 35 46 53 53 64 22 75 53 93 46 84 70Z',GOLD)+p('M64 31 74 61 64 77 54 61Z',LIGHT,3),
'field_stasis':p('M41 88 64 74 87 88V101H41Z',SHADE)+p('M64 22 83 39 79 77 64 91 49 77 45 39Z','#78a9aa')+p('M64 22V91L83 39Z','#456d79',3)+p('M64 22 45 39 64 55 83 39Z',LIGHT,3)+line('M64 58V78',LIGHT,3),
'field_stretcher':p('M24 64 85 34 103 47 42 79Z',LIGHT)+p('M42 79 103 47V57L43 89 24 74V64Z',SHADE)+p('M34 65 84 40 92 46 42 72Z','#849077',3)+p('M43 89 48 98 64 98 67 84Z',GOLD)+circle(54,99,7,SHADE)+p('M87 64 91 76 99 72 96 60Z',GOLD)+circle(95,76,6,SHADE),
'field_relay':p('M38 57 63 44 91 56V98L63 112 38 99Z',SHADE)+p('M38 57 63 71 91 56 63 44Z',LIGHT)+p('M63 71 91 56V98L63 112Z')+p('M44 73 57 79V94L44 88Z','#48636a',3)+line('M48 53 36 25 M80 52 95 25',INK,8)+line('M48 53 36 25 M80 52 95 25',LIGHT,4),
'field_crossing':p('M24 74 50 39 104 56 78 91Z',SHADE)+p('M24 65 50 30 104 47 78 82Z',LIGHT)+p('M24 65 24 74 78 91 78 82Z',SHADE)+p('M78 82 104 47V56L78 91Z',GOLD)+line('M43 59 92 75 M50 48 99 63 M34 70 82 86',INK,3),
'support_smoke':p('M34 82 64 70 94 82V103H34Z',SHADE)+p('M44 67 53 53 48 43 58 30 75 25 86 37 78 50 90 60 82 71 64 66 57 76Z',LIGHT)+line('M53 54 65 47 77 50',SHADE,4),
'transport_evacuator':p('M25 67 37 47 62 47 74 61H99L106 73V91H23V78Z',GOLD)+p('M42 51H59L69 63H36Z','#719294',3)+p('M75 66H98V83H75Z',LIGHT,2.2)+p('M83 69H90V73H95V78H90V82H83V78H78V73H83Z','#ac5943',1.4)+circle(39,92,11,SHADE)+circle(90,92,11,SHADE),
}
for name,body in icons.items():
    (OUT/(name+'.svg')).write_text(tile(body))
