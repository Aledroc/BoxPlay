"""Original short non-musical game UI Foley. No music, speech or external models.
The departure tail is cropped from the existing authorized CC0 recording.
"""
from pathlib import Path
import subprocess, wave, json
import numpy as np
from scipy.signal import butter,sosfilt
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/sounds/mission';OUT.mkdir(parents=True,exist_ok=True)
SR=22050; rng=np.random.default_rng(814062)
def shaped_noise(duration, low, high, decay):
    n=int(duration*SR); t=np.arange(n)/SR
    src=sosfilt(butter(2,[low,high],btype='bandpass',fs=SR,output='sos'),rng.normal(0,1,n))
    return src*np.minimum(1,t/.004)*np.exp(-t/decay)
def tap(duration=.16,base=560):
    n=int(duration*SR);t=np.arange(n)/SR
    # Short muted contact with an irregular, non-musical mechanical resonance.
    a=(np.sin(2*np.pi*base*t)+.23*np.sin(2*np.pi*base*1.89*t)+.11*np.sin(2*np.pi*base*2.71*t))*np.exp(-t/.031)*np.minimum(1,t/.003)
    return .26*a+.60*shaped_noise(duration,410,3000,.021)
def mix(duration,components):
    a=np.zeros(int(duration*SR))
    for pos,sound in components:
        start=int(pos*SR);a[start:start+len(sound)]+=sound[:len(a)-start]
    return a
def save(name,a):
    peak=max(abs(a));a=a/max(.001,peak)*.74
    a[-int(.015*SR):]*=np.linspace(1,0,int(.015*SR))
    with wave.open(str(OUT/name),'wb') as w:
        w.setparams((1,2,SR,0,'NONE','not compressed'));w.writeframes((a*32767).astype('<i2').tobytes())
save('task_open.wav',mix(.43,[(.00,tap(.15,420)),(.052,shaped_noise(.26,340,2400,.085)*.48),(.225,tap(.16,620)*.54)]))
save('task_progress.wav',mix(.23,[(.00,shaped_noise(.18,620,3400,.055)*.65),(.024,tap(.15,630))]))
save('task_complete.wav',mix(.56,[(.00,tap(.16,390)),(.09,shaped_noise(.30,270,2400,.095)*.38),(.18,tap(.17,620)),(.315,tap(.18,670)*.73)]))
save('task_failure.wav',mix(.62,[(.00,tap(.15,350)*.85),(.115,tap(.17,220)),(.26,shaped_noise(.31,170,1700,.12)*.50)]))
# A natural falling-away excerpt of the same CC0 rotor; short enough for debrief.
subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-ss','13','-i',str(ROOT/'assets/sounds/airlift/rotor.ogg'),'-t','2.3','-af','afade=t=in:st=0:d=0.07,afade=t=out:st=1.0:d=1.3,volume=1.15','-ac','1','-ar',str(SR),str(OUT/'departure.wav')],check=True)
(OUT/'SOURCES.json').write_text(json.dumps({
    'task_open.wav':{'source':'Original procedural non-musical relay/paper foley for Black Lotus','script':'art_source/audio/compose_mission_cues.py'},
    'task_progress.wav':{'source':'Original procedural non-musical tactile acknowledgment','script':'art_source/audio/compose_mission_cues.py'},
    'task_complete.wav':{'source':'Original procedural non-musical positive task acknowledgment','script':'art_source/audio/compose_mission_cues.py'},
    'task_failure.wav':{'source':'Original procedural non-musical muted failure acknowledgment','script':'art_source/audio/compose_mission_cues.py'},
    'departure.wav':{'source':'Existing authorized CC0 clip assets/sounds/airlift/rotor.ogg; Jo Brodie (JoBrodie)','license':'CC0 1.0','license_url':'https://creativecommons.org/publicdomain/zero/1.0/','recording':'https://commons.wikimedia.org/wiki/File:Chinook_helicopter_flying_over_Greenwich_in_London.ogg','edits':'2.3 s excerpt, fade in/out, mono 22050 Hz WAV'},
    'approach/landing/boarding':{'source':'Existing licensed assets/sounds/airlift/rotor.ogg, assets/sounds/brush/leaves_1.ogg and assets/sounds/footsteps/wood_2.ogg','credits':'See their SOURCES.json; no new external media fetched.'}
},indent=2)+'\n')
