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
    down_angle: float = 40.0       # thigh must tilt at least this far (degrees)
    up_angle: float = 22.0         # back within this of standing = rep finished
    min_rep: float = 0.8           # shorter than this is a stair step or a bump
    max_rep: float = 8.0           # longer than this is sitting down
    smoothing: float = 0.25        # seconds
    slow_smoothing: float = 2.0    # seconds
    settle_angle: float = 25.0     # how still "settled" is (walking still passes)
    first_settle: float = 3.0      # seconds until the first standing reference
    resettle: float = 10.0         # seconds in a new position before it becomes the reference
    drift: float = 10.0            # seconds, slow tracking of the standing reference
    max_gap: float = 1.0           # a longer hole in the data resets the tracking
    arm: float = 0.3               # seconds standing before a squat can start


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
        self.count = 0
        self.baseline = None
        self._reset()

    def _reset(self):
        self.last_t = self.fast = self.slow = self.candidate = None
        self.settled = 0.0
        self.rep_start = None
        self.peak = 0.0
        self.standing_for = 0.0
        self.armed = False
        self.guess_up = 0.0

    def _disarm(self):
        self.rep_start, self.armed, self.standing_for = None, False, 0.0

    def process(self, g, t):
        """Feed one sample. Returns True when a squat has just been completed."""
        c = self.c
        if self.last_t is not None and t - self.last_t > c.max_gap:
            self._reset()
        if self.last_t is None:
            self.last_t, self.fast, self.slow, self.candidate = t, g, g, g
            return False
        dt = t - self.last_t
        if dt <= 0:
            return False
        self.last_t = t
        self.fast = ema(self.fast, g, dt, c.smoothing)
        self.slow = ema(self.slow, g, dt, c.slow_smoothing)

        if angle(self.fast, self.candidate) < c.settle_angle:
            self.settled += dt
        else:
            self.candidate, self.settled = self.slow, 0.0

        # Until the real standing pose is learned, guess it: phone along the thigh.
        up = 1.0 if self.fast[1] >= 0 else -1.0
        if self.baseline is None and self.settled >= c.first_settle:
            self.baseline = self.slow
        if self.baseline is None and up != self.guess_up:
            self.guess_up = up
            self._disarm()
        standing = self.baseline if self.baseline is not None else (0.0, up, 0.0)
        if (self.baseline is not None and self.settled >= c.resettle
                and angle(self.slow, standing) > c.up_angle):
            self.baseline = self.slow
            self._disarm()
            return False

        tilt = angle(self.fast, standing)
        if tilt < c.up_angle:
            self.standing_for += dt
            if self.standing_for >= c.arm:
                self.armed = True
            done = False
            if self.rep_start is not None:
                length = t - self.rep_start
                done = self.peak >= c.down_angle and c.min_rep <= length <= c.max_rep
                self.rep_start = None
            if self.baseline is not None:
                self.baseline = ema(self.baseline, g, dt, c.drift)
            if done:
                self.count += 1
            return done
        self.standing_for = 0.0
        if not self.armed:
            return False
        if self.rep_start is None:
            self.rep_start, self.peak = t, tilt
        self.peak = max(self.peak, tilt)
        return False


def main(path):
    d = SquatDetector()
    with open(path, newline="") as f:
        for row in csv.DictReader(f):
            t = float(row["t"])
            if d.process((float(row["gx"]), float(row["gy"]), float(row["gz"])), t):
                print(f"{t:8.1f}s  squat #{d.count}  depth {d.peak:.0f} deg")
    print(f"total: {d.count}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
