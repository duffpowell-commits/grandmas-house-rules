#!/usr/bin/env python3
"""Original procedural winter score and effects. No samples or external melodies."""
from pathlib import Path
import math
import subprocess
import tempfile
import wave
import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parent.parent / "audio"
OUT.mkdir(exist_ok=True)
rng = np.random.default_rng(72841)

def samples(seconds):
    return np.arange(round(seconds * RATE), dtype=np.float64) / RATE

def freq(note):
    return 440 * 2 ** ((note - 69) / 12)

def note(n, length, kind):
    t = samples(length)
    f = freq(n)
    attack = np.minimum(t / .009, 1)
    tail = np.minimum((length - t) / .04, 1)
    if kind == "bell":
        y = (np.sin(2*np.pi*f*t)*.7*np.exp(-t*4.0)
             + np.sin(2*np.pi*f*2.01*t)*.18*np.exp(-t*8)
             + np.sin(2*np.pi*f*3.02*t)*.11*np.exp(-t*12))
    elif kind == "bass":
        y = (np.sin(2*np.pi*f*t)+.25*np.sin(2*np.pi*f*2*t))*np.exp(-t*5.5)*.65
    else:
        y = (np.sin(2*np.pi*f*t)*.78+.25*np.sin(2*np.pi*f*2*t))*np.exp(-t*6)
    return y * attack * tail

def sprinkle(length):
    t = samples(length)
    noise = rng.uniform(-1, 1, t.size)
    high = noise - np.concatenate(([0],noise[:-1]))
    bells = .4*np.sin(2*np.pi*2810*t) + .2*np.sin(2*np.pi*4160*t)
    return (high*.25 + bells) * np.minimum(t/.004,1) * np.exp(-t*35) * np.minimum((length-t)/.013,1)

def add(track, y, at, gain, pan=0):
    i = round(at*RATE)
    # Wrap tails at the loop boundary, eliminating a seam in the accompaniment.
    idx = (i + np.arange(len(y))) % len(track)
    track[idx,0] += y * gain * math.sqrt((1-pan)/2)
    track[idx,1] += y * gain * math.sqrt((1+pan)/2)

def write(path, data, peak=.85):
    data = np.asarray(data)
    data = data * (peak / max(float(np.max(np.abs(data))), 1e-10))
    pcm = np.rint(np.clip(data,-1,1)*32767).astype("<i2")
    with wave.open(str(path),"wb") as w:
        w.setnchannels(1 if data.ndim==1 else data.shape[1])
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())

# Original 16-bar, 3/4 winter arcade theme. Each phrase has a distinct contour;
# no quotation of any pre-existing song. Bouncy celesta, soft pluck and sleigh
# percussion. Chord tones are simple accompaniment; the melody is new.
beat = 60/116
bars = [
    ([60,64,67],[(0,76,.5),(.5,79,.5),(1.5,74,.5),(2,72,.8)]),
    ([57,60,64],[(0,69,.5),(.5,72,1),(2,76,.8)]),
    ([65,69,72],[(0,77,.9),(1,74,.5),(1.5,72,.5),(2,69,.8)]),
    ([67,71,74],[(0,71,.5),(1,74,.5),(1.5,79,1.2)]),
    ([64,67,71],[(0,76,.5),(.5,71,.5),(1,74,1),(2,76,.8)]),
    ([57,60,64],[(0,81,.7),(1,79,.5),(1.5,76,.5),(2,72,.8)]),
    ([62,65,69],[(0,74,.5),(.5,77,.5),(1.5,69,.5),(2,72,.8)]),
    ([67,71,74],[(0,74,.5),(1,71,.5),(2,67,.8)]),
    ([60,64,67],[(0,72,.5),(.5,76,.5),(1,79,.5),(2,83,.9)]),
    ([64,67,71],[(0,81,.5),(.5,79,.9),(1.5,76,.5),(2,71,.8)]),
    ([65,69,72],[(0,77,.6),(1,81,.5),(1.5,84,.5),(2,79,.8)]),
    ([62,65,69],[(0,77,.5),(1,72,.9),(2,74,.8)]),
    ([57,60,64],[(0,76,.5),(.5,72,.5),(1,69,.7),(2,72,.8)]),
    ([65,69,72],[(0,74,.6),(1,77,.5),(1.5,72,.5),(2,69,.8)]),
    ([67,71,74],[(0,71,.5),(.5,74,.5),(1,77,.5),(2,79,.8)]),
    ([60,64,67],[(0,76,.5),(1,72,.9),(2,67,.75)]),
]
music = np.zeros((round(len(bars)*3*beat*RATE),2))
for i,(chord,melody) in enumerate(bars):
    start=i*3*beat
    add(music,note(chord[0]-12,beat*1.1,"bass"),start,.19,-.1)
    for off in (1,2):
        for j,n in enumerate(chord):
            add(music,note(n,beat*.62,"pluck"), start+off*beat+j*.009,.058,-.2+j*.2)
    for off,n,dur in melody:
        tone = note(n,beat*dur+.2,"bell")
        add(music,tone,start+off*beat,.22,.08)
        add(music,tone,start+off*beat+.095,.025,-.42)
    for off in (0,.5,1,1.5,2,2.5):
        add(music,sprinkle(.10),start+off*beat,.04 if off%1 else .067,(-1 if off%1 else 1)*.35)
with tempfile.TemporaryDirectory() as temp:
    raw = Path(temp)/"music.wav"
    write(raw,music)
    subprocess.run(["ffmpeg","-y","-loglevel","error","-i",str(raw),"-c:a","libvorbis","-q:a","5",str(OUT/"snowlight.ogg")],check=True)

def whoosh(length, low, high, decay):
    t=samples(length); n=rng.uniform(-1,1,t.size)
    n=(n-np.concatenate(([0],n[:-1])))*.45
    phase=2*np.pi*(low*t+(high-low)*t*t/(2*length))
    return (n*.65+.35*np.sin(phase))*np.minimum(t/.015,1)*np.exp(-t*decay)*np.minimum((length-t)/.025,1)
write(OUT/"throw.wav",whoosh(.145,520,170,15))
t=samples(.18); n=rng.uniform(-1,1,t.size)
write(OUT/"hit.wav",(n*.48+.5*np.sin(2*np.pi*(110*t-80*t*t)))*np.minimum(t/.002,1)*np.exp(-t*32)*np.minimum((.18-t)/.03,1))
write(OUT/"roll.wav",whoosh(.26,150,420,9))
for name,notes in (("win",[72,77,81,86]),("lose",[69,65,62])):
    length=.7 if name=="win" else .65
    out=np.zeros(round(length*RATE))
    for i,n in enumerate(notes):
        y=note(n,.28,"bell")
        at=round((i*.105)*RATE)
        out[at:at+len(y)] += y
    write(OUT/(name+".wav"),out)
