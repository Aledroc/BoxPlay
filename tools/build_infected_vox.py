#!/usr/bin/env python3
"""Cut short original game cues from the public-domain human growls or
the project's existing CC0 recordings. No music, no voice model."""
import argparse, array, hashlib, json, math, os, pathlib, random, subprocess, tempfile
P=argparse.ArgumentParser()
P.add_argument('--source-dir',type=pathlib.Path,required=True)
P.add_argument('--project',type=pathlib.Path,required=True)
P.add_argument('--output',type=pathlib.Path,required=True)
args=P.parse_args();out=args.output;out.mkdir(parents=True,exist_ok=True)
SR=24000
source_defs=[
 ('monster_growls.ogg','eb501126fa193851a3786fb69bc858b9014f0f4d','https://commons.wikimedia.org/wiki/File:Monster_growls.ogg'),
 ('monster_growls_2.ogg','cba715f6de775ef2241af358900196681a353dcc','https://commons.wikimedia.org/wiki/File:Monster_growls_2.ogg')]
inputs=[]
for name,checksum,url in source_defs:
 p=args.source_dir/name
 if p.exists() and hashlib.sha1(p.read_bytes()).hexdigest()==checksum: inputs.append((p,url,'stilgar, public domain',checksum))
# Existing user-authorized real short monster recordings are also valid material.
existing_json=json.loads((args.project/'assets/sounds/SOURCES.json').read_text())
for name in ['Creature.Zombie.Attack.wav','Creature.Zombie.Hit.wav','Creature.HitFloor.wav','Creature.Player.Scream.1.wav','Creature.Player.Scream.2.wav']:
 p=args.project/'assets/sounds/edited'/name
 meta=existing_json.get(name,{})
 if not any('commons.wikimedia.org' in item[1] for item in inputs) and p.exists() and meta.get('license')=='CC0-1.0':inputs.append((p,meta['source_url'],'CC0-1.0, existing project effect',hashlib.sha1(p.read_bytes()).hexdigest()))
if not inputs:raise SystemExit('No authorized clips available')
def run(*a,**kw):return subprocess.check_output(a,stderr=subprocess.DEVNULL,**kw)
def decoded(p):
 a=array.array('h');a.frombytes(run('ffmpeg','-hide_banner','-loglevel','error','-i',str(p),'-f','s16le','-ac','1','-ar',str(SR),'-'))
 return a
def rms(x):
 return math.sqrt(sum(v*v for v in x)/max(1,len(x)))
def candidates(a,source_index):
 step=SR//50; levels=[rms(a[i:i+step]) for i in range(0,len(a),step)]
 top=max(levels,default=0)
 threshold=max(55,top*.11)
 ranges=[];start=None;last=None
 for i,v in enumerate(levels):
  if v>threshold:
   if start is None:start=i
   last=i
  elif start is not None and i-last>6:
   ranges.append((max(0,start-1)*step,min(len(a),(last+2)*step)));start=None
 if start is not None:ranges.append((max(0,start-1)*step,min(len(a),(last+2)*step)))
 if not ranges:ranges=[(0,len(a))]
 result=[]
 for start,end in ranges:
  if end-start<.16*SR:continue
  # Different nonoverlapping voiced excerpts, maximum 1.12 s per cut.
  for i in range(start,end,int(.75*SR)):
   j=min(end,i+int(1.12*SR))
   if j-i<.16*SR:continue
   chunk=a[i:j];power=rms(chunk)
   if power<threshold*.55:continue
   zcr=sum(1 for x,y in zip(chunk,chunk[1:]) if (x>=0)!=(y>=0))/max(1,len(chunk))
   result.append({'src':source_index,'start':i/SR,'len':(j-i)/SR,'rms':power,'zcr':zcr,'samples':chunk})
 return result
pool=[]
for i,(p,url,credit,sha) in enumerate(inputs):
 a=decoded(p);cs=candidates(a,i);pool+=cs
 print('VOX_INPUT',p.name,'duration',round(len(a)/SR,2),'candidates',len(cs),'credit',credit)
if len(pool)<5:raise SystemExit('Not enough active speech-like excerpts')
# Select different recorded excerpts for each profile. ZCR roughly separates
# airy/raspy and heavy voiced material; category pitch/filter is modest,
# not a single waveform shifted for every creature.
rng=random.Random(226)
profiles={
 'walker':(.99,.50,1.0,4800),
 'runner':(1.18,.37,1.3,6300),
 'brute':(.83,.64,.65,3600),
 'swamper':(.93,.57,1.15,3900),
 'spitter':(1.12,.40,1.5,6600),
 'screamer':(1.16,.64,1.45,7100),
 'bomber':(1.07,.42,1.1,5100),
 'tank':(.79,.72,.58,3000),
 'queen':(.87,.75,.9,4300),
 'commander':(.91,.63,.95,4500)
}
used=set();manifest=[]
def choose(family,role,variation):
 rate,duration,brightness,_=profiles[family]
 # Prefer not to repeat source segments until exhausted.
 target=.12*brightness if role=='alert' else .17*brightness if role=='attack' else .14*brightness
 avail=[(i,x) for i,x in enumerate(pool) if i not in used]
 if not avail:used.clear();avail=list(enumerate(pool))
 # Avoid one actor being a single repeatedly pitched sample.
 scored=sorted(avail,key=lambda it:abs(it[1]['zcr']-target)+(.045 if it[1]['len']<.35 else 0)+rng.uniform(0,.035))
 i,x=scored[0];used.add(i);return x
def output(family,role,variant,custom=None):
 rate,dur,_,lowpass=profiles[family]
 if role=='hurt':dur=.26;rate*=1.08
 elif role=='attack':dur=min(.74,dur+.12);rate*=1.05
 elif role=='cast':dur=min(1.1,dur+.37)
 x=choose(family,role,variant)
 # trim to the strongest short region rather than extending a moan.
 wanted=int(SR*dur*rate);a=x['samples']
 if len(a)>wanted:
  bounds=range(0,max(1,len(a)-wanted+1),max(1,SR//20))
  start=max(bounds,key=lambda i:rms(a[i:i+wanted]))
  a=a[start:start+wanted]
 else:start=0
 if len(a)<SR*.12:raise SystemExit('empty cue')
 peak=max(abs(v) for v in a)
 gain=min(.16*32767/max(1.,rms(a)),.86*32767/max(1,peak))
 a=array.array('h',(max(-32767,min(32767,round(v*gain))) for v in a))
 with tempfile.NamedTemporaryFile(suffix='.raw') as raw:
  raw.write(a.tobytes());raw.flush()
  real_duration=len(a)/(SR*rate)
  fadeout=min(.08,real_duration*.20);fadein=min(.012,real_duration*.08)
  path=out/(custom or f'Creature.Infected.{family}.{role}.{variant}.ogg')
  filt=f'asetrate={int(SR*rate)},aresample={SR},highpass=f=105,lowpass=f={lowpass},acompressor=threshold=-22dB:ratio=2.8:attack=6:release=65:makeup=2,alimiter=limit=0.72:level=false,afade=t=in:st=0:d={fadein:.4f},afade=t=out:st={max(0,real_duration-fadeout):.4f}:d={fadeout:.4f}'
  subprocess.run(['ffmpeg','-nostdin','-v','error','-y','-f','s16le','-ar',str(SR),'-ac','1','-i',raw.name,'-af',filt,'-c:a','libvorbis','-q:a','3',str(path)],check=True)
  inp,url,credit,sha=inputs[x['src']]
  manifest.append({'file':path.name,'source_file':inp.name,'source_url':url,'license_credit':credit,'source_sha1':sha,'source_start':round(x['start']+start/SR,3),'source_duration':round(len(a)/SR,3),'duration':round(real_duration,3),'rate':round(rate,3),'role':role,'family':family,'sha256':hashlib.sha256(path.read_bytes()).hexdigest()})
for family in profiles:
 for v in (1,2):output(family,'alert',v)
 output(family,'attack',1)
for f in ['walker','runner','brute','swamper','tank','commander']:output(f,'hurt',1)
for family in ['spitter','screamer','queen','commander']:output(family,'cast',1)
(out/'VOX_SOURCES.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2))
# Short listening montage: six contrasting alerts then a cast/hit, separated
# by silence so the listener can compare recordings. No background music.
files=[out/f'Creature.Infected.{f}.alert.1.ogg' for f in ['walker','runner','brute','swamper','tank','commander']]+[out/'Creature.Infected.screamer.cast.1.ogg',out/'Creature.Infected.walker.hurt.1.ogg']
samples=array.array('h')
for p in files:
 samples.extend(decoded(p));samples.extend([0]*int(SR*.40))
with tempfile.NamedTemporaryFile(suffix='.raw') as raw:
 raw.write(samples.tobytes());raw.flush()
 subprocess.run(['ffmpeg','-nostdin','-v','error','-y','-f','s16le','-ar',str(SR),'-ac','1','-i',raw.name,'-c:a','libmp3lame','-b:a','64k',str(out/'vox_preview.mp3')],check=True)
print('VOX_RESULT',len(manifest),'clips',len(pool),'candidate excerpts',sum(1 for x in inputs if x[1].startswith('https://commons.wikimedia.org')),'new source files')
