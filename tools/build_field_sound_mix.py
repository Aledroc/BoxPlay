"""Black Lotus R227: remaster existing, repository-owned/authorized SFX.
No downloaded files, no music, no character VO, no change to R226 infected voices.
Run from project root with Python 3 and FFmpeg. Existing recordings are retained.
"""
from pathlib import Path
import math, json, hashlib, subprocess, array, random, tempfile
ROOT=Path(__file__).resolve().parents[1]
S=ROOT/'assets/sounds'
O=S/'edited/r227'
RATE=24000
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def decode(p, filter='highpass=f=45'):
    raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(p),'-af',filter,'-ar',str(RATE),'-ac','1','-f','f32le','-'])
    a=array.array('f');a.frombytes(raw);return a
def db(x):return round(20*math.log10(max(1.e-9,x)),2)
def metrics(a):
    pk=max(abs(x) for x in a)
    rms=math.sqrt(sum(x*x for x in a)/len(a))
    return {'seconds':round(len(a)/RATE,4),'peak_db':db(pk),'rms_db':db(rms)}
def fade(a,ms=8):
    n=min(len(a)//3,int(RATE*ms/1000))
    for k in range(n):
        a[k]*=k/max(1,n)
        a[-1-k]*=k/max(1,n)
    return a
def path(id):
    p=S/'edited'/id
    return p if p.exists() else S/id
# Correct sound semantics where legacy assets used monster vocal or reload clicks.
# All component clips are already licensed project SFX. No synthetic gun acoustics.
# offset (s), gain, duration maximum (s), tone filter. 
Foley={
 'Creature.HitFloor.wav':[('footsteps/gravel_3.ogg',0,.78,.26,'lowpass=f=1700'),('bar/impact.ogg',.014,.40,.25,'lowpass=f=1150')],
 'Creature.Crawl.wav':[('brush/leaves_1.ogg',0,.62,.24,'lowpass=f=1900'),('footsteps/gravel_1.ogg',.025,.35,.22,'lowpass=f=1250')],
 'Creature.Footstep.Dry.wav':[('footsteps/gravel_2.ogg',0,.85,.23,'lowpass=f=2900')],
 'Creature.Footstep.Wet.wav':[('footsteps/water_2.ogg',0,.83,.25,'lowpass=f=3700')],
 'Creature.Limb.Lost.wav':[('footsteps/water_4.ogg',0,.70,.19,'highpass=f=150,lowpass=f=2200'),('bar/impact.ogg',.025,.32,.14,'lowpass=f=1250')],
 'Object.Barrel.Place.wav':[('bar/impact.ogg',0,.75,.30,'highpass=f=60'),('footsteps/gravel_0.ogg',.025,.45,.26,'lowpass=f=1800')],
 'Object.Pickup.wav':[('Weapon.Reload.sidearm.Start.wav',0,.61,.20,'highpass=f=180,lowpass=f=5000'),('bar/card1.ogg',.025,.36,.19,'highpass=f=220')],
 'Shot.Grenade.Bounce.wav':[('bar/clink.ogg',0,.58,.18,'highpass=f=240,lowpass=f=4500'),('footsteps/gravel_1.ogg',.012,.44,.17,'highpass=f=160')],
 'Shot.HitWall.1.wav':[('footsteps/gravel_2.ogg',0,.78,.19,'highpass=f=450,lowpass=f=5200'),('bar/impact.ogg',.006,.25,.13,'highpass=f=350')],
 'Shot.HitWall.2.wav':[('footsteps/gravel_4.ogg',0,.75,.18,'highpass=f=320,lowpass=f=4400'),('bar/clink.ogg',.008,.21,.10,'lowpass=f=4200')],
 'Shot.HitWall.3.wav':[('footsteps/gravel_0.ogg',0,.72,.16,'highpass=f=750,lowpass=f=5600'),('bar/impact.ogg',.014,.30,.12,'highpass=f=550')],
 'Stratagem.Drop.Heavy.wav':[('bar/impact.ogg',0,.76,.30,'lowpass=f=900'),('footsteps/gravel_3.ogg',.055,.46,.32,'lowpass=f=2100'),('Object.Barrel.Place.wav',.12,.2,.26,'lowpass=f=1100')],
 'Stratagem.Beacon.wav':[('Stratagem.InputReady.wav',0,.58,.20,'lowpass=f=3500'),('bar/clink.ogg',.06,.22,.11,'highpass=f=420')],
 'CLICK.wav':[('Weapon.Empty.Click.wav',0,.60,.075,'highpass=f=340,lowpass=f=5500'),('bar/card2.ogg',.012,.23,.09,'highpass=f=340')],
}
def target(id):
    if id.startswith('Weapon.') and id.endswith('.Fire.wav'): return (-3,-18,3)
    if 'Explosion' in id or 'Detonate' in id or id=='World.End.wav':return (-2.5,-19,2)
    if id.startswith('footsteps/') or id.startswith('brush/'):return (-8,-25,4)
    if id.startswith('Creature.'):return (-7,-24,3)
    if id.startswith('bar/'):return (-7,-24,4)
    if id.startswith('mission/') or id.startswith('Stratagem.Input') or id=='CLICK.wav':return (-8,-23,4)
    return (-5,-22,3)
def remaster(id):
    p=path(id);src=decode(p)
    before=metrics(src)
    if id in Foley:
        layers=[]
        for component,offset,gain,limit,eq in Foley[id]:
            clip=decode(path(component),eq)[:round(RATE*limit)]
            fade(clip,9);layers.append((round(RATE*offset),gain,clip))
        src=array.array('f',[0])*max(off+len(c) for off,g,c in layers)
        for off,g,c in layers:
            for i,v in enumerate(c):src[off+i]+=v*g
    else:
        # Keep the original transients and recording identity. Remove DC and
        # only very short clicks at edges; never normalize silence into noise.
        fade(src,4)
    pk,rms,boost=target(id)
    m=metrics(src);g=10**(min(pk-m['peak_db'],rms-m['rms_db'],boost)/20)
    # Allow gain reductions for unusually loud source material, no compression.
    for i in range(len(src)):src[i]=max(-.97,min(.97,src[i]*g))
    out=O/(id.rsplit('.',1)[0]+'.ogg');out.parent.mkdir(parents=True,exist_ok=True)
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(RATE),'-ac','1','-i','-','-c:a','libvorbis','-q:a','5',str(out)],input=src.tobytes(),check=True)
    after=metrics(decode(out,'anull'))
    assert after['peak_db']<-.5 and after['seconds']>.035,(id,after)
    return {'source':str(p.relative_to(S)),'sha256_source':sha(p),'before':before,'after':after,'gain_db':round(20*math.log10(g),2),'sha256':sha(out),'file':str(out.relative_to(S)), 'components': [{'source':str(path(c).relative_to(S)),'sha256':sha(path(c)),'offset':o,'gain':v,'seconds':t,'filter':e} for c,o,v,t,e in Foley.get(id,[])]}
def main():
    ids=set()
    for p in (S/'edited').glob('*.wav'):
        id=p.name
        # Canonical infected names already point to R226 Ogg. Never revive legacy sounds.
        if id.startswith('Creature.Zombie.') or id in ('Creature.Acid.Cast.wav','Creature.Spitter.Cast.wav','Creature.Devil.Cast.wav','Creature.Screamer.Cast.wav'):continue
        ids.add(id)
    for folder in ('footsteps','brush','mission'):
        ids.update(str(p.relative_to(S)) for p in (S/folder).iterdir() if p.suffix in ('.wav','.ogg'))
    ids.update('bar/'+p.name for p in (S/'edited/bar').glob('*.ogg') if p.name!='fire_crackle.ogg')
    ids.update(('Field.Echo.Beep.wav','World.End.wav','airlift/rope_slide.ogg'))
    manifest={id:remaster(id) for id in sorted(ids)}
    (O/'SOURCES.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
    print('R227_REMIX',len(manifest),'cues;',sum(bool(v['components']) for v in manifest.values()),'new foley compositions')
    print('R227_CATEGORIES', {k:sum(id.startswith(k) for id in manifest) for k in ('Weapon.','Creature.','Stratagem.','footsteps/','bar/','mission/','brush/')})
if __name__=='__main__':main()
