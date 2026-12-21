"""Synthetic pocket signals for SquatDetector. Not a substitute for real recordings."""
import math, random, sys
from squat_detector import SquatDetector
HZ = 25

def rot(axis, deg, v):
    a = math.radians(deg); x, y, z = axis; c, s = math.cos(a), math.sin(a)
    d = x*v[0]+y*v[1]+z*v[2]
    cr = (y*v[2]-z*v[1], z*v[0]-x*v[2], x*v[1]-y*v[0])
    return tuple(v[i]*c + cr[i]*s + axis[i]*d*(1-c) for i in range(3))

def run(script, rng):
    # Phone roughly upright in a front pocket: random lean, random facing.
    g0 = rot((0,0,1), rng.uniform(-25,25), (0, rng.choice([-1,1]), 0))
    az = rng.uniform(0, 2*math.pi); 
    ax = (math.cos(az), 0, math.sin(az))
    d, t = SquatDetector(), 0.0
    for kind, secs, n, depth in script:
        for i in range(int(secs*HZ)):
            p = i/HZ; flex = 0.0; base = g0
            if kind == "squat":
                per = secs/n; ph = (p % per)/per
                act = 0.75
                flex = depth*math.sin(math.pi*ph/act)**2 if ph < act else 0
            elif kind == "walk": flex = 5 + depth*math.sin(2*math.pi*0.8*p)
            elif kind == "shuffle": flex = 12 + 18*math.sin(2*math.pi*0.65*p)
            elif kind == "slowwalk": flex = 5 + depth*math.sin(2*math.pi*0.65*p)
            elif kind == "stairs": flex = 28 + 32*math.sin(2*math.pi*0.7*p)
            elif kind == "sit": flex = 85*min(1, p/1.2, (secs-p)/1.2)
            elif kind == "sway": flex = 10*math.sin(2*math.pi*0.4*p)
            elif kind == "bounce": flex = 14*math.sin(2*math.pi*1.2*p)
            elif kind == "hand": base = rot((1,0,0), 65*(1 if g0[1]<0 else -1), g0)
            g = rot(ax, flex, base)
            # Footsteps: a short jolt each time a foot lands, twice per stride.
            cadence = {"walk": 1.6, "slowwalk": 1.3, "shuffle": 1.3, "stairs": 1.4}.get(kind)
            jolt = abs(rng.gauss(0, 0.03))
            if cadence and (p * cadence) % 1 < 2 / HZ / (1 / cadence):
                jolt += rng.uniform(0.35, 0.8)
            g = tuple(c + rng.gauss(0, 0.03) for c in g)
            d.process(g, t, jolt); t += 1/HZ
    return d.count

CASES = {
 "10 squats, 80 deg":        (10, [("stand",6,0,0),("squat",40,10,80),("stand",5,0,0)]),
 "10 shallow squats, 55 deg":(10, [("stand",6,0,0),("squat",30,10,55),("stand",5,0,0)]),
 "20 quick squats, 2.2 s":   (20, [("stand",6,0,0),("squat",44,20,70),("stand",5,0,0)]),
 "slow squats, 6 s each":    (8,  [("stand",6,0,0),("squat",48,8,75),("stand",5,0,0)]),
 "walk + squats + walk":     (15, [("walk",60,0,20),("squat",52,15,75),("walk",60,0,20)]),
 "start in hand, pocket it": (10, [("hand",8,0,0),("walk",20,0,18),("squat",40,10,75)]),
 "20 light dips, 22 deg":    (20, [("stand",6,0,0),("squat",50,20,22),("stand",5,0,0)]),
 "15 half squats, 40 deg":   (15, [("stand",6,0,0),("squat",40,15,40),("stand",5,0,0)]),
 "slow shuffle, 5 min":      (0,  [("slowwalk",300,0,25)]),
 "shuffle, small back swing": (0, [("shuffle",300,0,0)]),
 "10 min walking":           (0,  [("walk",600,0,22)]),
 "2 min stairs":             (0,  [("stand",6,0,0),("stairs",120,0,0)]),
 "sway and bounce":          (0,  [("stand",6,0,0),("sway",120,0,0),("bounce",120,0,0)]),
 "sit down 5x, 30 s each":   (0,  [("stand",15,0,0),("sit",30,0,0)]*5+[("stand",10,0,0)]),
}
bad = 0
for name, (want, script) in CASES.items():
    got = sorted(run(script, random.Random(s)) for s in range(40))
    ok = abs(got[20]-want) <= max(1, 0.1*want)
    bad += not ok
    print(f"{'ok ' if ok else 'BAD'} {name:28s} want {want:3d}  got min/median/max {got[0]}/{got[20]}/{got[-1]}")
sys.exit(bool(bad))
