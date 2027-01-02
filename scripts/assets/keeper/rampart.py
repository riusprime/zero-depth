"""Rampart. Four independent load-bearing legs and a hinged facial plate."""
import numpy as np
from kinematics import Pose, key, orient, rx, smooth, vec

LEGS = [('ForeR', -1, 1), ('ForeL', 1, 1), ('HindR', -1, -1), ('HindL', 1, -1)]


def anatomy(r):
    r.add('Barrel', None, 0, 39, -5)
    r.add('Chest', 'Barrel', 0, 44, 9)
    r.add('Plate', 'Chest', 0, 45, 28)
    r.add('Brow', 'Plate', 0, 47, 45)
    x, y, z = r.v.T
    leg = smooth(abs(x), 11, 20)*smooth(abs(z), 4, 14)*smooth(y, 41, 22)
    leg = np.maximum(leg, smooth(y, 17, 12))
    plate = smooth(z, 22, 38)*smooth(abs(x), 27, 16)*smooth(y, 20, 28)
    leg *= 1-plate
    r.paint('Plate', plate)
    r.split('Barrel', 'Chest', 1-plate-leg, smooth(z, -11, 18))
    for name, s, h in LEGS:
        fore = h == 1
        hip = (25*s, 37, 22) if fore else (23*s, 34, -22)
        knee = (29*s, 22, 20) if fore else (25*s, 21, -19)
        ankle = (30*s, 8, 24) if fore else (25*s, 8, -24)
        r.add(name, 'Chest' if fore else 'Barrel', *hip)
        r.add(name+'Lower', name, *knee)
        r.add(name+'Paw', name+'Lower', *ankle)
        w = leg*(x*s > 0)*(z*h > 0)
        paw = smooth(y, 14, 8)
        r.paint(name+'Paw', w*paw)
        r.split(name+'Lower', name, w*(1-paw), smooth(y, 16, 27))
    r.skin(1)


# Drop, drive, roll, spine pitch, facial plate pitch, yaw.
READY = (-3, 0, 0, 1, 0, 0)
RUN = (-6, 4, 0, 8, 16, 0)
ACTION = {
    'charge': [(0, *READY), (10, -5, -1, -4, 3, 6, 3), (18, -3, -2, -3, 0, -6, 3),
               (25, -6, -2, 1, 5, 10, -2), (36, -4, -3, 4, 1, 0, -3),
               (45, -7, -4, -1, 7, 17, 1), (57, -9, -6, 0, 9, 23, 0),
               (63, *RUN), (79, *RUN)],
    'bank': [(0, *RUN), (8, -10, 4, 8, 11, 24, 10), (18, -6, 0, 11, 2, 9, 17),
             (30, -5, -3, 7, 3, 14, 11), (43, -9, -6, 2, 8, 22, 4),
             (48, *RUN), (68, *RUN)],
    'slump': [(0, *RUN), (4, -11, 6, 3, 15, 28, -3), (10, -2, -5, -6, -7, -18, 5),
              (19, -13, -2, -8, 12, 23, -8), (28, -11, -1, -6, 10, 17, -10),
              (43, -12, -1, -7, 11, 21, -9), (61, -11, -1, -6, 10, 18, -6),
              (76, -7, -2, 2, 6, 9, 4), (88, -2, 0, 0, 0, -3, 0), (96, *READY)],
}


def sample(r, clip, ticks, t):
    phase = t*2*np.pi/ticks
    a, b = np.sin(phase), np.cos(phase)
    rush = t - {'charge': 63, 'bank': 48}.get(clip, 999)
    if clip == 'walk':
        body = vec(-5-1.6*np.cos(phase*2), .45*b, 2.8*a, 2+1.6*b, 3+2*a, 3*b)
    elif clip == 'idle':
        body = vec(-3+.8*a, .55*b, 1.1*b, 1-.85*a, -2*a, 1.8*b)
    else:
        body = key(t, ACTION[clip])
    if rush >= 0:
        q = rush*2*np.pi/16
        body += vec(-2.6*np.sin(q), .7*np.sin(q), 1.6*np.sin(2*q),
                    3.2*np.sin(q), 2*np.sin(q-.4), .8*np.sin(q))
    drop, drive, bank, pitch, brow, yaw = body
    p = Pose(r, vec(-bank*.32, drop, drive), orient(yaw*.56, pitch*.48, bank*.64))
    p.world('Chest', orient(yaw, pitch, bank))
    p.world('Plate', orient(yaw*1.1, brow, bank*.6))
    for i, (name, s, h) in enumerate(LEGS):
        ankle = name+'Paw'
        step, lift, heel = 0, 0, 0
        if clip == 'walk':
            f = (t/ticks + (.5 if s > 0 else 0) + (.68 if h < 0 else 0)) % 1
            step = 12.35*(1-4*f+4*smooth(f, .5, 1))
            lift = 6*np.sin(np.pi*2*max(f-.5, 0))**1.5
            heel = 14*np.sin(np.pi*2*f)*smooth(f, .26, .5)
        elif rush >= 0:
            g = (rush/16 + (.12 if s > 0 else 0) + (.46 if h < 0 else 0)) % 1
            f = min(g/.57, 1.)
            step = (1-2*f+2*smooth(g, .57, 1))*12.5
            lift = 11*np.sin(np.pi*max((g-.57)/.43, 0))**1.35
            heel = 1.6*lift
        elif clip == 'charge' and h > 0:
            # Lift, hook forward, rake across the floor, then replace the paw.
            k = t - (3 if s < 0 else 21)
            step, lift, heel = key(k, [(0, 0, 0, 0), (8, 9, 7, -15), (13, 12, 0, -3),
                                       (20, -8, 0, 9), (28, 0, 0, 0)])
        elif clip == 'bank':
            step = 7*s*np.sin(t*np.pi/48)
            lift = 5*np.sin(np.pi*smooth(t, i*8, i*8+13))
        elif clip == 'slump':
            step = h*6*np.sin(np.pi*smooth(t, 3, 89))
            lift = 5*np.sin(np.pi*smooth(t, 5, 15))
        if clip in ('charge', 'bank') and -6 < rush < 0:
            step = smooth(rush, -6, 0)*(12.5 - (5 if s > 0 else 0) if h > 0 else -10)
            lift = 5*np.sin(np.pi*smooth(rush, -6, 0)) if h > 0 else 0
        paw = rx(heel)
        target = r.rest[ankle]+vec(0, lift, step)
        sole = r.v[(r.v[:, 1] < 5) & (r.v[:, 0]*s > 0) & (r.v[:, 2]*h > 0)]
        target[1] = lift - ((sole - r.rest[ankle]) @ paw[1]).min()
        pole = vec(.8*s, 0, -h)
        p.two_link((name, name+'Lower', ankle), target, pole, paw, pole)
    return p


def build(r):
    anatomy(r)
    for name, ticks in [('idle', 120), ('walk', 20), ('charge', 79), ('bank', 68), ('slump', 96)]:
        r.clip(name, ticks, lambda t: sample(r, name, ticks, t))
