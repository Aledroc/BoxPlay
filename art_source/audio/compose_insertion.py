"""Original 6-second Black Lotus cue; no borrowed score or recording.
Render using the local TimGM6mb virtual instrument, FluidSynth, NumPy,
then encode as Ogg with ffmpeg. MIDI is supplied as editable source.
"""
import ctypes as C
from pathlib import Path
import math, struct, wave, subprocess
import numpy as np
ROOT=Path(__file__).parent
RATE=44100
DURATION=6.1
EVENTS=[]
def note(ch,n,t,d,v):
    EVENTS.extend([(t,1,ch,n,v),(t+d,0,ch,n,0)])
def chord(ch,notes,t,d,v):
    for i,n in enumerate(notes):note(ch,n,t+i*.009,d-i*.009,max(1,v-i*3))
# An angular, restrained six-second original score written for first ground
# contact at 3.2 s, broad low brass arrival and a soft, suspended release.
# Program numbers are General MIDI zero-based, purely musical instruments.
programs={0:48,1:51,2:60,3:61,4:47,5:45,6:52}
# strings weave through a distinct minor / suspended harmonic journey
for t,d,ns,v in [(0,1.08,[38,45,52,53],47),(1.04,1.1,[39,46,55,57],57),(2.07,1.17,[43,50,53,58],66),(3.18,1.22,[38,45,50,57,64],83),(4.33,1.0,[38,45,52,53],46)]:
    chord(0,ns,t,d,v)
    chord(1,[n+12 for n in ns[1:]],t+.04,d-.03, max(22,v-28))
# low short, deliberately uneven string plucks; pressure grows, no loop
for i,(t,n) in enumerate([(0.12,38),(.39,45),(.74,42),(.91,45),(1.18,39),(1.43,46),(1.62,43),(1.9,46),(2.09,43),(2.29,50),(2.51,46),(2.66,53),(2.83,50),(2.99,46)]):
    note(5,n,t,.13 if i<9 else .10,45+min(i*3,40))
# original short horn call, a rising turn followed by a broad descent
for t,n,d,v in [(1.18,50,.44,63),(1.76,57,.29,72),(2.15,55,.38,78),(2.66,61,.38,85),(3.18,64,.28,105),(3.48,62,.34,90),(3.84,57,.65,76),(4.58,53,.54,46)]:
    note(2,n,t,d,v)
for t,ns,d,v in [(2.17,[43,50],.56,64),(2.81,[46,53],.30,73),(3.18,[38,45,50],.90,94),(4.18,[38,45],.55,55)]:
    chord(3,ns,t,d,v)
chord(6,[57,62,64],3.18,1.18,52)
# Music percussion: orchestral rolls and a restrained final cymbal swell.
for t,n,v in [(0.01,38,78),(.56,45,53),(1.05,39,75),(1.55,46,63),(1.81,39,67),(2.10,43,82),(2.38,43,72),(2.60,45,79),(2.80,43,87),(3.0,45,94),(3.18,38,112),(3.72,38,59)]:
    note(4,n,t,.18,v)
for t,n,v in [(0,36,72),(.61,41,57),(1.05,36,73),(1.61,38,54),(1.91,38,53),(2.1,43,67),(2.45,38,64),(2.67,38,70),(2.88,38,81),(3.06,38,87),(3.18,36,108),(3.18,49,85),(3.18,57,73),(3.9,41,48)]:
    note(9,n,t,.18,v)
# editable Standard MIDI File, 480 ticks/qn, 120 BPM. Use explicit events.
def vlq(v):
    a=[v&127];v>>=7
    while v:a.insert(0,(v&127)|128);v>>=7
    return bytes(a)
midi_events=[(0,-5,bytes([0xff,0x51,3,7,0xa1,0x20]))]
for ch,p in programs.items():midi_events.append((0,-4,bytes([0xc0|ch,p])))
for t,on,ch,n,v in EVENTS:midi_events.append((round(t*960),on,bytes([(0x90 if on else 0x80)|ch,n,v])))
track=b'';last=0
for t,order,data in sorted(midi_events):
    track+=vlq(t-last)+data;last=t
track+=b'\x00\xff\x2f\x00'
(ROOT/'insertion.mid').write_bytes(b'MThd'+struct.pack('>IHHH',6,0,1,480)+b'MTrk'+struct.pack('>I',len(track))+track)
lib=C.CDLL('libfluidsynth.so.3')
P=C.c_void_p
def api(n,ret,*args):
    f=getattr(lib,n);f.argtypes=args;f.restype=ret;return f
new_settings=api("new_fluid_settings",P)
settings_num=api("fluid_settings_setnum",C.c_int,P,C.c_char_p,C.c_double)
new_synth=api("new_fluid_synth",P,P)
load=api("fluid_synth_sfload",C.c_int,P,C.c_char_p,C.c_int)
program=api("fluid_synth_program_change",C.c_int,P,C.c_int,C.c_int)
cc=api("fluid_synth_cc",C.c_int,P,C.c_int,C.c_int,C.c_int)
on=api("fluid_synth_noteon",C.c_int,P,C.c_int,C.c_int,C.c_int)
off=api("fluid_synth_noteoff",C.c_int,P,C.c_int,C.c_int)
render=api("fluid_synth_write_float",C.c_int,P,C.c_int,P,C.c_int,C.c_int,P,C.c_int,C.c_int)
gain=api("fluid_synth_set_gain",None,P,C.c_float)
settings=new_settings();settings_num(settings,b"synth.sample-rate",RATE)
synth=new_synth(settings)
assert load(synth,b"/usr/share/sounds/sf2/TimGM6mb.sf2",1)>=0
gain(synth,.73)
for ch,p in programs.items():
    program(synth,ch,p)
    cc(synth,ch,10,{0:42,1:88,2:60,3:67,4:64,5:38,6:78}[ch])
    cc(synth,ch,91,36 if ch!=5 else 22)
cc(synth,9,91,26)
N=round(DURATION*RATE)
out=np.zeros((N,2),dtype=np.float32);cursor=0
for t,ison,ch,n,v in sorted(EVENTS)+[(DURATION,0,0,0,0)]:
    end=min(N,round(t*RATE));count=end-cursor
    if count>0:
        l=np.zeros(count,dtype=np.float32);r=l.copy()
        assert render(synth,count,l.ctypes.data,0,1,r.ctypes.data,0,1)==0
        out[cursor:end,0]=l;out[cursor:end,1]=r;cursor=end
    if ison:on(synth,ch,n,v)
    else:off(synth,ch,n)
time=np.arange(N)/RATE
# Audio is the rendered composition; gentle fade and mastering only.
out*=np.minimum(1,time/.045)[:,None]
out*=np.clip((DURATION-time)/.96,0,1)[:,None]**1.25
out*=.84/max(np.max(abs(out)),1e-8)
with wave.open(str(ROOT/'insertion.wav'),'wb') as w:
    w.setnchannels(2);w.setsampwidth(2);w.setframerate(RATE);w.writeframes((out*32767).astype('<i2').tobytes())
subprocess.run(["ffmpeg","-v","error","-y","-i",str(ROOT/"insertion.wav"),"-c:a","libvorbis","-q:a","5",str(ROOT/"insertion.ogg")],check=True)
print("Original score",N/RATE,"seconds, peak",float(np.max(abs(out))),"edit MIDI",len(track))
