"""Scorpion hunter. Independent legs, asymmetric pincers and a six-link tail."""
import numpy as np
from kinematics import Pose, key, orient, rx, smooth, vec

TAIL = [(5, 33, -19), (9, 41, -35), (10, 53, -40), (6, 62, -30),
        (-1, 64, -16), (-7, 61, 0), (-24.7, 37.7, 36.3)]
LEGS = {
    'FrontR': [(-8, 21, 12), (-9, 16, 23), (-9.6, 3.4, 27.1)],
    'FrontL': [(16, 22, 6), (31, 16, 10), (43, .7, 16)],
    'BackR': [(-8, 23, -12), (-19, 20, -23), (-26, 7, -39)],
    'BackL': [(14, 23, -11), (30, 20, -16), (40, 4.3, -20)],
}
PINCERS = {
    'PincerR': [(-18, 30, 8), (-27, 24, 21), (-25, 16, 34), (-14, 8, 48)],
    'PincerL': [(19, 30, 8), (24, 21, 20), (26, 12, 34), (25, 0, 47)],
}


def anatomy(r):
    r.add('Carapace', None, 2, 27, -2)
    r.add('Head', 'Carapace', 3, 30, 12)
    x, y, z = r.v.T
    paths = {
        'Carapace': [(2, 30, -15), (3, 29, 1), (3, 30, 17)],
        'Head': [(1, 35, -13), (2, 39, 3), (3, 32, 18)],
    }
    for name, points in {**LEGS, **PINCERS, 'Tail': TAIL}.items():
        parent = 'Carapace'
        for i, point in enumerate(points):
            bone = name+str(i+1)
            if name == 'Tail' and i == 6:
                bone = 'HookTip'
            r.add(bone, parent, *point)
            parent = bone
        paths[name] = points
    # Distance along each centreline gives the joint blend parameter. Cull other
    # branches explicitly where two pincers fold over the head and front legs.
    distances, params = [], []
    for name, points in paths.items():
        d, q = [], []
        for i, (start, end) in enumerate(zip(points, points[1:])):
            segment = np.subtract(end, start)
            delta = r.v-start
            t = np.clip(delta @ segment / (segment @ segment), 0, 1)
            d.append(np.linalg.norm(delta - t[:, None]*segment, axis=1))
            q.append(t + i)
        D = np.min(d, axis=0)
        if name in ('Carapace', 'Head'):
            D -= 7.3
        elif name == 'Tail':
            D -= 2
            D += np.where((y < 35) & (z > -24), 30, 0)
            D += np.where((y < 49) & (z > -27) & (z < 8), 20, 0)
            D -= np.where((y > 48.5) & (z > -2), 16, 0)
        elif name == 'PincerR':
            D -= 4.3
            D += np.where((x > -16) & (z < 31) & (y < 17), 20, 0)
        elif name == 'PincerL':
            D -= 1
            D += np.where((x > 31) & (z < 18) & (y < 24), 20, 0)
        distances.append(D)
        params.append(np.take_along_axis(np.array(q), np.argmin(d, axis=0)[None, :], axis=0)[0])
    d = np.array(distances)
    influence = np.exp(-(d-d.min(axis=0))/1.25)
    influence /= influence.sum(axis=0)
    for (name, points), w, q in zip(paths.items(), influence, params):
        if name in ('Carapace', 'Head'):
            r.paint(name, w)
        else:
            for i in range(len(points)-1):
                f = smooth(q, i-.29, i+.29) if i else 1
                g = smooth(q, i+.71, i+1.29) if i < len(points)-2 else 0
                r.paint(name+str(i+1), w*(f-g))
    r.skin(2)


# Tail coil, aim, stinger lift, chassis depression, pitch and pincer opening.
READY = (0, 8, 0, -4, 0, 0)
CAST = (33, 21, 5, -6, 5, 7)
PULL = (-12, 22, -7, -7, -5, 12)
ACTION = {
    'cast': [(0, *READY), (14, 6, 13, -7, -5, 5, 10), (32, -14, 22, -5, -6, -1, 7),
             (47, -23, 24, -12, -8, -5, 1), (53, -20, 24, -14, -8, -5, 0),
             (57, 14, 25, -9, -6, 1, 4), (60, *CAST), (64, 21, 23, 6, -7, 6, 7),
             (75, 12, 23, 2, -5, 2, 6), (94, 19, 24, 5, -6, 3, 11),
             (102, 27, 24, 7, -8, 5, 13), (108, 8, 23, -4, -7, 0, 11),
             (116, *PULL), (126, -16, 21, -6, -8, -6, 14), (143, 4, 16, 6, -6, 4, 6),
             (159, -3, 12, -4, -5, -2, 2), (179, 2, 9, 1, -4, 0, 1), (197, *READY)],
    'miss': [(0, *CAST), (6, 5, 21, 9, -8, 6, 12), (15, -13, 14, -11, -6, -4, 14),
             (25, -7, 9, -8, -7, -1, 6), (42, 4, 5, 6, -6, 4, 3),
             (60, -2, 8, -3, -4, 0, 0), (81, *READY)],
}


def sample(r, clip, ticks, t):
    phase = t*2*np.pi/ticks
    a, b = np.sin(phase), np.cos(phase)
    walk = clip == 'walk'
    if clip in ACTION:
        pose = key(t, ACTION[clip])
    elif walk:
        pose = vec(3*a, 10+4*b, 2*a, -6+b, 2*a, 4)
    else:
        pose = vec(2*b, 8+6*a, 3*a, -4+.7*a, b, 1.5*b)
    coil, yaw, lift, drop, pitch, spread = pose
    p = Pose(r, vec(1.3*a if walk else 0, drop, coil*.13),
             orient(3*b if walk else 0, pitch, -2*a if walk else 0))
    p.fk('Head', rx(-pitch*.45))
    for j in range(6):
        delay = (5-j)*.32
        if clip in ACTION:
            angle = key(t+delay, ACTION[clip])[0]
        else:
            angle = coil+1.6*np.sin(phase-.54*j)
        # Lead with the thick base. The last three links lag and unroll.
        turn = [0, .07, .16, .63, .85, 1][j]
        curl = [1, .95, .63, .08, -.12, -.46][j]
        # Lift the stinger over the dorsal crest while the tail coils.
        arch = smooth(angle, 2, -17)*[0, 0, 3, 10, 12, 14][j]
        p.world('Tail'+str(j+1), orient(turn*yaw, angle*curl + lift*j/5 - arch, 0))
    for j, (name, points) in enumerate(LEGS.items()):
        root, knee, toe = (name+str(k) for k in (1, 2, 3))
        target = vec(*points[-1])
        target[1] = 1.15 if name == 'FrontR' else .25
        if walk:
            f = (t/ticks + (.5 if j in (1, 2) else 0)) % 1
            target[2] += 9.7*(1-4*f+4*smooth(f, .5, 1))
            target[1] += 6.5*np.sin(np.pi*2*max(f-.5, 0))**1.5
        side = -1 if j % 2 == 0 else 1
        pole = vec(.35*side, 1, .5 if j < 2 else -.7)
        p.two_link((root, knee, toe), target, pole, np.eye(3), pole)
    for name, s in [('PincerR', -1), ('PincerL', 1)]:
        reach = 2*s*a if walk else 0
        p.world(name+'1', orient(s*spread*.45, -9+reach, 0))
        p.world(name+'2', orient(s*spread, -15+2*reach, 0))
        p.world(name+'3', orient(s*(spread+2*b), -14-2*reach, s*spread*.4))
    return p


def build(r):
    anatomy(r)
    for name, ticks in [('idle', 120), ('walk', 24), ('cast', 197), ('miss', 81)]:
        r.clip(name, ticks, lambda t: sample(r, name, ticks, t))
