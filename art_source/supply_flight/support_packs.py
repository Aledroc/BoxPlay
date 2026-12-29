#!/usr/bin/env python3
"""Generate original game support pack views from the approved canvas costume.
No external drawings; retain the exact eight illustrated body/strap projections.
"""
from softpack import fitted_uv, R, B, O
import math
for kind in ('supply','medical','repair','survey','courier','screen'):
    rows=[]
    for i in range(8):
        a,b=fitted_uv(i,kind)
        rows.append(f'<g transform="translate({128*i} 0)">{a}</g><g transform="translate({128*i} 128)">{b}</g>')
    root=R/'assets/stratagems/supply_flight'
    (root/f'wear_{kind}_turnaround.svg').write_text('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="256" viewBox="0 0 1024 256">'+''.join(rows)+'</svg>\n')
    pieces=[]
    for i in range(8):
        a,_=fitted_uv(i,kind);theta=i*math.pi/4
        pivot=(O[0]-23.5*math.cos(theta)*B,O[1]+(23.*.96-23.5*math.sin(theta)*.36)*B)
        pieces.append(f'<g transform="translate({240*i+120-pivot[0]:.4f} {110-pivot[1]:.4f})">{a}</g>')
    (root/f'loose_{kind}_turnaround.svg').write_text('<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="220" viewBox="0 0 1920 220">'+''.join(pieces)+'</svg>\n')
    # One marked outer face for the actual ground sprite; catalogue is separate.
    a,_=fitted_uv(5,kind);theta=5*math.pi/4
    pivot=(O[0]-23.5*math.cos(theta)*B,O[1]+(23.*.96-23.5*math.sin(theta)*.36)*B)
    (R/f'assets/stratagems/pack_{kind}.svg').write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128"><g transform="translate({64-pivot[0]:.4f} {64-pivot[1]:.4f})">{a}</g></svg>\n')
