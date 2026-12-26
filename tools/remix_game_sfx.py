"""Remix existing authorized project SFX only. No synthesis, music, or
external audio. Existing source recordings remain unchanged. Preserve exact
source and FFmpeg filter for every derived cue in SOURCE_EDITS.json.
"""
from pathlib import Path
import json,subprocess
R=Path(__file__).resolve().parents[1];S=R/'assets/sounds';O=S/'edited';m=O/'SOURCE_EDITS.json';manifest=json.loads(m.read_text())
# Distinct equalization, trims and playback pitch between the existing game
# sound recordings. These are artistic audio mixes rather than new recordings.
records={
 'm16a1':('Weapon.UZI.Fire.wav','highpass=f=75,equalizer=f=740:t=q:w=1:g=2.5,lowpass=f=10000,volume=.83'),
 'm1_carbine':('Weapon.Pistol.Fire.wav','asetrate=25000,aresample=22050,highpass=f=95,lowpass=f=7600,volume=.84'),
 'ithaca_37':('Weapon.ShotGun.Fire.wav','highpass=f=42,equalizer=f=140:t=q:w=1:g=2.5,lowpass=f=7900,volume=.90'),
 'm14':('Weapon.Pistol.Fire.wav','asetrate=18300,aresample=22050,equalizer=f=220:t=q:w=1:g=3,lowpass=f=8200'),
 'ak47':('Weapon.UZI.Fire.wav','asetrate=19500,aresample=22050,highpass=f=68,equalizer=f=240:t=q:w=1:g=3.0'),
 'm3_grease_gun':('Weapon.UZI.Fire.wav','asetrate=17000,aresample=22050,lowpass=f=4600,equalizer=f=440:t=q:w=1:g=3'),
 'tunnel_rat':('Weapon.ShotGun.Fire.wav','atrim=duration=0.35,highpass=f=72,equalizer=f=1500:t=q:w=1.5:g=1.8'),
 'xm177':('Weapon.UZI.Fire.wav','asetrate=24500,aresample=22050,highpass=f=155,equalizer=f=1800:t=q:w=1:g=2'),
 'm21':('Weapon.Pistol.Fire.wav','asetrate=17500,aresample=22050,highpass=f=50,equalizer=f=155:t=q:w=1:g=2.7'),
 'crossbow':('Shot.Grenade.Bounce.wav','atrim=duration=0.17,asetrate=18400,aresample=22050,highpass=f=180,lowpass=f=2900,volume=.34'),
 'm1911':('Weapon.Pistol.Fire.wav','highpass=f=95,equalizer=f=290:t=q:w=1:g=2,volume=.92'),
 'sw_model_10':('Weapon.Pistol.Fire.wav','asetrate=19000,aresample=22050,equalizer=f=350:t=q:w=1:g=3.2'),
 'blooper_m79':('Weapon.ShotGun.Fire.wav','atrim=duration=0.29,asetrate=17500,aresample=22050,lowpass=f=2600,volume=.75'),
 'flare_gun':('Shot.Rocket.Fire.wav','atrim=duration=0.46,highpass=f=400,lowpass=f=4700,volume=.51'),
 'm26':('Shot.Grenade.Bounce.wav','atrim=duration=0.15,highpass=f=210,lowpass=f=4500,volume=.72'),
 'm18_smoke':('Shot.Grenade.Bounce.wav','atrim=duration=0.17,asetrate=20500,aresample=22050,lowpass=f=2900,volume=.70'),
 'm34_wp':('Shot.Grenade.Bounce.wav','atrim=duration=0.14,asetrate=25200,aresample=22050,highpass=f=400,volume=.72'),
 'claymore':('Weapon.Mine.Place.wav','highpass=f=180,lowpass=f=4300,atrim=duration=0.24,volume=.77'),
 'dynamite':('Object.Barrel.Place.wav','atrim=duration=0.21,asetrate=18500,aresample=22050,lowpass=f=2900,volume=.8'),
 'm60':('Weapon.UZI.Fire.wav','asetrate=16700,aresample=22050,lowpass=f=7000,equalizer=f=150:t=q:w=1:g=3.4'),
 'flamethrower_m2a1':('ambient/campfire.ogg','atrim=start=1.0:duration=0.22,highpass=f=120,lowpass=f=3500,volume=.63'),
 'm79_thumper':('Weapon.ShotGun.Fire.wav','asetrate=19000,aresample=22050,atrim=duration=0.35,lowpass=f=5100,volume=.8'),
 'm67_recoilless':('Weapon.Rocket.Fire.wav','asetrate=17300,aresample=22050,highpass=f=40,equalizer=f=115:t=q:w=1:g=3.5'),
 'm72_law':('Weapon.Rocket.Fire.wav','asetrate=23400,aresample=22050,highpass=f=70,equalizer=f=450:t=q:w=1:g=2.1')}
extra={
 'Creature.HitFloor.wav':('Creature.HitFloor.wav','lowpass=f=2900,highpass=f=75,alimiter=limit=.8'),
 'Creature.Zombie.Attack.wav':('Creature.Zombie.Attack.wav','highpass=f=75,lowpass=f=5700,alimiter=limit=.77'),
 'Creature.Zombie.Hit.wav':('Creature.Zombie.Hit.wav','highpass=f=110,lowpass=f=4200,volume=.72'),
 'Creature.Crawl.wav':('Creature.HitFloor.wav','atrim=duration=0.28,asetrate=18500,aresample=22050,lowpass=f=900,volume=.35'),
 'Creature.Acid.Cast.wav':('Creature.Zombie.Attack.wav','atrim=duration=0.30,asetrate=17000,aresample=22050,highpass=f=140,lowpass=f=2500,volume=.65'),
 'Creature.Spitter.Cast.wav':('Creature.Zombie.Hit.wav','atrim=duration=0.24,asetrate=25000,aresample=22050,highpass=f=220,lowpass=f=3200,volume=.65'),
 'Creature.Devil.Cast.wav':('Shot.Rocket.Fire.wav','atrim=duration=0.29,asetrate=19000,aresample=22050,lowpass=f=3500,volume=.65'),
 'Creature.Screamer.Cast.wav':('Creature.Zombie.Ambience.2.wav','atrim=duration=1.2,asetrate=25000,aresample=22050,highpass=f=190,lowpass=f=6500,volume=.70'),
 'Object.Barrel.Place.wav':('Object.Barrel.Place.wav','highpass=f=110,lowpass=f=5200,volume=.92'),
 'Object.Mine.Detonate.wav':('Object.Mine.Detonate.wav','highpass=f=42,equalizer=f=110:t=q:w=1:g=2.5,alimiter=limit=.84'),
 'Object.Pickup.wav':('Object.Pickup.wav','highpass=f=160,lowpass=f=6700,volume=.73'),
 'Shot.Grenade.Bounce.wav':('Shot.Grenade.Bounce.wav','highpass=f=220,lowpass=f=4600,volume=.7'),
 'Shot.HitWall.1.wav':('Shot.HitWall.1.wav','highpass=f=150,lowpass=f=4400,volume=.78'),
 'Shot.HitWall.2.wav':('Shot.HitWall.2.wav','highpass=f=190,lowpass=f=5100,volume=.77'),
 'Shot.HitWall.3.wav':('Shot.HitWall.3.wav','highpass=f=115,lowpass=f=4800,volume=.72'),
 'Weapon.Mine.Place.wav':('Weapon.Mine.Place.wav','highpass=f=130,lowpass=f=5200,volume=.81'),
 'CLICK.wav':('CLICK.wav','atrim=duration=0.11,highpass=f=400,lowpass=f=5200,volume=.70'),
 'Stratagem.Drop.Heavy.wav':('Object.Barrel.Place.wav','asetrate=17000,aresample=22050,lowpass=f=2400,equalizer=f=140:t=q:w=1:g=3,volume=.85'),
 'Stratagem.Drop.Air.wav':('Effect.Explosion.wav','asetrate=18000,aresample=22050,highpass=f=45,lowpass=f=3500,volume=.70')}
for i in range(1,5):extra[f'Creature.Zombie.Ambience.{i}.wav']=(f'Creature.Zombie.Ambience.{i}.wav','highpass=f=100,lowpass=f=4400,volume=.72')
for i in range(1,3):extra[f'Creature.Player.Scream.{i}.wav']=(f'Creature.Player.Scream.{i}.wav','highpass=f=100,lowpass=f=7500,volume=.82')
for model,src in [('rifle','Shot.HitWall.2.wav'),('heavy','Object.Barrel.Place.wav'),('sidearm','CLICK.wav'),('throwable','Shot.Grenade.Bounce.wav')]:
 extra[f'Weapon.Reload.{model}.Start.wav']=(src,'atrim=duration=0.12,highpass=f=250,lowpass=f=5800,volume=.74')
 extra[f'Weapon.Reload.{model}.Finish.wav']=('Object.Barrel.Place.wav',f'atrim=duration=0.19,highpass=f={170 if model=="heavy" else 370},lowpass=f=6300,volume=.81')
for name,(src,filter) in {**{f'Weapon.{k}.Fire.wav':v for k,v in records.items()},**extra}.items():
 # A separately licensed source replacement takes precedence over this legacy recipe.
 if manifest.get(name,{}).get('preserve_source') or (manifest.get(name,{}).get('source_url','').startswith('https://freesound.org/') and manifest[name].get('source_format')=='public HQ preview MP3'):
  continue
 # Resample source before rate-based filters so the intended pitch is
 # relative to the original recording, then standardize output and limit.
 af='aresample=22050,'+filter+',alimiter=limit=.9'
 subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-i',str(S/src),'-af',af,'-ac','1','-ar','22050','-c:a','pcm_s16le',str(O/name)],check=True)
 manifest[name]={'source':src,'filter':af,'description':'Edited existing authorized project recording; no synthesis. Campfire source CC0 in ambient/SOURCES.json.' if src.startswith('ambient/') else 'Edited existing authorized project recording; no synthesis.'}
m.write_text(json.dumps(manifest,ensure_ascii=False,indent=2))
print(len(records),'individual game equipment fire cues;',len(extra),'creature, reload, impact, deploy and menu edits')
