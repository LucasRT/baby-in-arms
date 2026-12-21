"""Python mirror of BabyInArmsCore/SquatDetector.swift, for offline tuning on recorded CSVs.

Usage:  python3 squat_detector.py recording.csv
CSV columns: t,gx,gy,gz   (seconds; gravity in the phone's own axes)

Keep this file and SquatDetector.swift in step: same constants, same order of operations.
"""
import csv
import math
import sys
from dataclasses import dataclass


@dataclass
class Config:
    min_depth: float = 15.0        # a dip shallower than this is not a rep (degrees)
    start_angle: float = 12.0      # tilting past this starts a rep
    up_angle: float = 8.0          # back within this of standing = rep finished
    min_cycle: float = 1.5         # reps closer together than this are steps (stairs)
    min_rep: float = 0.6           # shorter than this is a step or a bump
    max_rep: float = 8.0           # longer than this is sitting down
    smoothing: float = 0.25        # seconds
    slow_smoothing: float = 2.0    # seconds
    settle_angle: float = 25.0     # how still "settled" is (walking still passes)
    first_settle: float = 3.0      # seconds until the first standing reference
    guess_angle: float = 22.0      # near "phone along the thigh" counts as standing
    still_angle: float = 5.0       # moving less than this during `arm` counts as still
    resettle: float = 10.0         # seconds in a new position before it becomes the reference
    resettle_angle: float = 22.0   # how far that position must be from the old reference
    drift: float = 10.0            # seconds, slow tracking of the standing reference
    max_gap: float = 1.0           # a longer hole in the data resets the tracking
    arm: float = 0.3               # seconds standing before a rep can start
    walk_window: float = 4.0       # seconds before a rep in which to look for steps
    walk_steps: int = 2            # this many too-fast dips in the window means walking
    impact: float = 0.3            # user acceleration (g) of a footstep landing


def unit(v):
    n = math.sqrt(sum(c * c for c in v))
    return tuple(c / n for c in v) if n > 1e-9 else None


def angle(a, b):
    a, b = unit(a), unit(b)
    if a is None or b is None:
        return 0.0
    return math.degrees(math.acos(max(-1.0, min(1.0, sum(x * y for x, y in zip(a, b))))))


def ema(old, new, dt, tau):
    k = 1 - math.exp(-dt / tau)
    return tuple(o + (n - o) * k for o, n in zip(old, new))


class SquatDetector:
    def __init__(self, config=None):
        self.c = config or Config()
        self.reps = []          # (end time, depth in degrees, seconds)
        self.baseline = None
        self.learned = False    # baseline came from settling, not from a quick guess
        self.steps = []         # end times of too-fast dips
        self.last_end = None    # end time of the last dip that was not too fast
        self._reset()

    @property
    def count(self):
        return len(self.reps)

    def _reset(self):
        self.last_t = self.fast = self.slow = self.candidate = None
        self.settled = 0.0
        self._disarm()
        self.guess_up = 0.0

    def _disarm(self):
        self.rep_start, self.peak, self.armed, self.standing_for = None, 0.0, False, 0.0
        self.anchor = None
        self.jolt = 0.0

    def process(self, g, t, accel=0.0):
        """Feed one sample: gravity, time, and the size of user acceleration in g if known.

        Returns the depth of a rep that has just finished, else None."""
        c = self.c
        if self.last_t is not None and t - self.last_t > c.max_gap:
            self._reset()
        if self.last_t is None:
            self.last_t, self.fast, self.slow, self.candidate = t, g, g, g
            return None
        dt = t - self.last_t
        if dt <= 0:
            return None
        self.last_t = t
        self.fast = ema(self.fast, g, dt, c.smoothing)
        self.slow = ema(self.slow, g, dt, c.slow_smoothing)

        if angle(self.fast, self.candidate) < c.settle_angle:
            self.settled += dt
        else:
            self.candidate, self.settled = self.slow, 0.0

        if not self.learned and self.settled >= c.first_settle:
            self.baseline, self.learned = self.slow, True
        if self.baseline is None:
            # Not learned yet: guess that standing puts gravity along the phone's long axis.
            up = 1.0 if self.fast[1] >= 0 else -1.0
            if up != self.guess_up:
                self.guess_up = up
                self._disarm()
            # Only while still: walking passes through this pose without stopping.
            if angle(self.fast, (0.0, up, 0.0)) >= c.guess_angle:
                self.standing_for = 0.0
            elif self.standing_for == 0.0 or angle(self.fast, self.anchor) > c.still_angle:
                self.anchor, self.standing_for = self.fast, dt
            else:
                self.standing_for += dt
                if self.standing_for >= c.arm:
                    self.baseline, self.armed = self.fast, True
            return None
        if self.settled >= c.resettle and angle(self.slow, self.baseline) > c.resettle_angle:
            self.baseline = self.slow
            self._disarm()
            return None

        tilt = angle(self.fast, self.baseline)
        if tilt >= c.up_angle:
            self.standing_for = 0.0
            if not self.armed:
                return None
            if self.rep_start is None:
                if tilt < c.start_angle:
                    return None
                self.rep_start, self.peak, self.jolt = t, 0.0, 0.0
            self.jolt = max(self.jolt, accel)
            self.peak = max(self.peak, tilt)
            return None

        self.standing_for += dt
        if self.standing_for >= c.arm:
            self.armed = True
        self.baseline = ema(self.baseline, g, dt, c.drift)
        if self.rep_start is None:
            return None
        start, depth = self.rep_start, self.peak
        length = t - start
        self.rep_start = None
        # Footsteps land hard; a squat, even a quick one, is smooth.
        if length < c.min_rep or self.jolt >= c.impact:
            if depth < c.min_depth:
                return None  # a wobble, not a step
            self.steps = [s for s in self.steps if s > t - c.walk_window] + [t]
            return None
        previous, self.last_end = self.last_end, t
        self.settled = 0.0  # a real dip: the phone is not resting in a new position
        if depth < c.min_depth or length > c.max_rep:
            return None
        if previous is not None and t - previous < c.min_cycle:
            return None
        if sum(1 for s in self.steps if s > start - c.walk_window) >= c.walk_steps:
            return None
        self.reps.append((t, depth, length))
        return depth


def level(depth):
    return "deep" if depth >= 55 else "half" if depth >= 30 else "light"


def main(path):
    d = SquatDetector()
    with open(path, newline="") as f:
        for row in csv.DictReader(f):
            t = float(row["t"])
            accel = math.dist((0, 0, 0), (float(row.get("ax") or 0), float(row.get("ay") or 0), float(row.get("az") or 0)))
            depth = d.process((float(row["gx"]), float(row["gy"]), float(row["gz"])), t, accel)
            if depth is not None:
                print(f"{t:8.1f}s  rep  depth {depth:.0f} deg  {level(depth)}")
    print(f"total: {d.count}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
