"""Original non-musical game atmospherics, periodic noise and droplets."""
import numpy as np
from scipy.io.wavfile import write
from scipy.signal import butter,sosfilt
from pathlib import Path
import subprocess, argparse
parser=argparse.ArgumentParser(description='Build original Black Lotus environment SFX')
parser.add_argument('--output', type=Path, default=Path('assets/sounds/ambient'))
base=parser.parse_args().output; base.mkdir(parents=True,exist_ok=True)
sr=24000; rng=np.random.default_rng(20261230)
def noise(n,lo,hi):
    f=np.fft.rfftfreq(n,1/sr)
    taper=(f/(lo+1e-8))**3/(1+(f/(lo+1e-8))**3) / np.sqrt(1+(f/hi)**6)
    taper[0]=0
    z=(rng.standard_normal(f.size)+1j*rng.standard_normal(f.size))*taper
    x=np.fft.irfft(z,n)
    return x/(np.std(x)+1e-8)
def env(n,lo,hi,depth):
    x=noise(n,lo,hi)
    return np.clip(1+depth*x,.25,2.4)
def droplets(n,rate,amp,lo,hi,duration):
    length=int(sr*duration); t=np.arange(length)/sr
    out=np.zeros(n)
    for _ in range(int(n/sr*rate)):
        i=int(rng.integers(n))
        f=float(rng.uniform(lo,hi))
        # Broadband impact and a short, damped, pitched water tick.
        tau=float(rng.uniform(.004,.016))
        event=(rng.standard_normal(length)*.55+np.sin(2*np.pi*f*t)*.45)*np.exp(-t/tau)
        event*=np.minimum(1,t/.0008)
        out[(i+np.arange(length))%n]+=event*amp*float(rng.uniform(.25,1.3))
    return out
def render(name,x):
    x=np.asarray(x);x-=x.mean(axis=0)
    # Moderate headroom, preserve dynamic texture, no clipping.
    x*=min(.15/(np.sqrt(np.mean(x*x))+1e-8),.70/(np.max(np.abs(x))+1e-8))
    # Circular short crossfade across cut to keep decoded loop quiet.
    k=360;blend=np.sin(np.linspace(0,np.pi/2,k))**2
    tail=x[-k:].copy();head=x[:k].copy()
    if x.ndim==2:blend=blend[:,None]
    x[-k:]=tail*(1-blend)+head*blend
    x=x[k:]
    write(base/(name+'.wav'),sr,(x*32767).astype(np.int16))
    subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-i',str(base/(name+'.wav')),'-c:a','libvorbis','-q:a','2',str(base/(name+'.ogg'))],check=True)
    (base/(name+'.wav')).unlink()
    print(name,'seconds',len(x)/sr,'rms_db',20*np.log10(np.sqrt(np.mean(x*x))), 'peak_db',20*np.log10(np.max(np.abs(x))))
# Wind: spacious broadband air, not a rising tonal effect.
n=sr*18
common=(.65*noise(n,55,520)+.20*noise(n,300,1700)+.07*noise(n,1100,4100))*env(n,.07,.45,.32)
wind=np.stack([common+.17*noise(n,210,2100),common+.17*noise(n,210,2100)],axis=1)
render('weather_wind',wind)
# Rain: broad tiny drops and soft patter, no thunder or musical material.
n=sr*20
common=.29*noise(n,180,820)+.45*noise(n,550,3700)
rain=np.stack([common+.27*noise(n,350,4800)+droplets(n,29,.49,800,2300,.055),common+.27*noise(n,350,4800)+droplets(n,29,.49,800,2300,.055)],axis=1)
rain*=env(n,.1,.55,.13)[:,None]
render('weather_rain',rain)
# River: mono emitter; turbulent body with little irregular high splashes.
n=sr*16
river=.61*noise(n,105,780)*env(n,.4,3.8,.29)+.30*noise(n,420,2400)*env(n,.6,5.5,.20)+.1*noise(n,1600,4800)+droplets(n,9,.35,500,1300,.065)
render('river_current',river)
