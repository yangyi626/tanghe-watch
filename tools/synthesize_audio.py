#!/usr/bin/env python3
"""Original offline score and foley for TangHe (MIT). No external samples or services."""
from pathlib import Path
import subprocess,wave
import numpy as np
RATE=22050
ROOT=Path(__file__).resolve().parents[1]/'assets/audio'
ROOT.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(626)
def save(name,a,loop=False):
    a=np.clip(a,-0.93,0.93)
    if loop:
        n=min(2205,len(a)//8)
        a[:n]*=np.linspace(0,1,n);a[-n:]*=np.linspace(1,0,n)
    p=ROOT/(name+'.wav')
    with wave.open(str(p),'wb') as w:
        w.setnchannels(1);w.setsampwidth(2);w.setframerate(RATE);w.writeframes((a*32767).astype('<i2').tobytes())
    if loop:
        subprocess.run(['ffmpeg','-y','-v','error','-i',str(p),'-c:a','libvorbis','-q:a','4',str(p.with_suffix('.ogg'))],check=True)
        p.unlink()
def note(f,d,kind='flute'):
    t=np.arange(int(d*RATE))/RATE
    env=np.minimum(t/0.2,1)*np.minimum((d-t)/0.4,1)
    vibrato=0.0025*np.sin(2*np.pi*4.5*t)
    phase=2*np.pi*f*t+vibrato*2*np.pi*f
    if kind=='flute':
        a=np.sin(phase)+0.16*np.sin(2*phase)+0.045*np.sin(3*phase)
        a+=rng.normal(0,0.015,len(t))
    elif kind=='bow':
        a=sum(np.sin(phase*k)/(k*k) for k in range(1,7))
        env=np.minimum(t/1.0,1)*np.minimum((d-t)/1.5,1)
    else:
        a=np.sin(phase)+0.3*np.sin(2*phase);env=np.exp(-t*2)*np.minimum(t/0.012,1)
    return a*env*0.15
for title in ['palace','road','village']:
    a=np.zeros(RATE*48)
    for offset in [0,12,24,36]:
        for f in [98,146.83,196]:
            n=note(f,12,'bow')*0.2;a[offset*RATE:offset*RATE+len(n)]+=n
    melody=[293.66,329.63,392,440,392,329.63,293.66,220,293.66,392,440,587.33]
    if title=='palace':melody=[x*0.5 for x in melody]
    for i,f in enumerate(melody):
        start=int((2+i*3.6)*RATE);n=note(f,2.5,'bow' if title=='palace' else 'flute')
        a[start:start+len(n)]+=n*0.65
        p=note(f*0.5,1.4,'pluck');a[start:start+len(p)]+=p*0.35
    save(title,a,True)
a=np.zeros(RATE*24)
for i in range(48):
    start=int(i*0.5*RATE);d=0.46;t=np.arange(int(d*RATE))/RATE
    drum=np.sin(2*np.pi*(49*t+14*(1-np.exp(-8*t))))*np.exp(-t*8)
    drum+=rng.normal(0,0.1,len(t))*np.exp(-t*25)
    a[start:start+len(t)]+=drum*(0.22 if i%4==0 else 0.10)
for off in range(0,24,4):
    n=note(98,4,'bow')*0.55;a[off*RATE:off*RATE+len(n)]+=n
save('watch',a,True)
t=np.arange(RATE*20)/RATE
noise=rng.normal(0,1,len(t));smooth=np.convolve(noise,np.ones(80)/80,mode='same')
wave_noise=np.convolve(noise,np.ones(12)/12,mode='same')
save('sea_wind',(smooth*0.4+wave_noise*0.11)*(0.6+0.4*np.sin(t*0.6)**2),True)
save('room',smooth*0.12+0.008*np.sin(2*np.pi*62*t),True)
t=np.arange(int(RATE*0.22))/RATE
save('step',rng.normal(0,0.09,len(t))*np.exp(-t*27)+np.sin(2*np.pi*95*t)*np.exp(-t*40)*0.2)
t=np.arange(int(RATE*1.8))/RATE
save('bell',sum(np.sin(2*np.pi*f*t)*np.exp(-t*2.5)*a for f,a in [(784,.15),(1176,.08),(1661,.03)]))
t=np.arange(int(RATE*1.3))/RATE
save('impact',np.sin(2*np.pi*(48*t+4*(1-np.exp(-t*10))))*np.exp(-t*5)*0.45+rng.normal(0,.17,len(t))*np.exp(-t*14))
t=np.arange(int(RATE*.6))/RATE
save('cloth',np.convolve(rng.normal(0,.15,len(t)),np.ones(8)/8,mode='same')*np.sin(np.pi*t/.6)**2)
print('Original score and foley created:',len(list(ROOT.iterdir())))
