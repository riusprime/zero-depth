"""Suspended healer with a rigid crystal supported by both palms and five robe panels."""
import numpy as np
from kinematics import Pose, orient, ry, smooth, vec
from fabric import Fabric


def anatomy(r):
    r.add('Body', None, 0, 51, 0)
    r.add('Neck', 'Body', 0, 61, 4)
    r.add('Flower', 'Neck', 0, 85, 10)
    r.add('Hood1', 'Neck', 0, 76, -9)
    r.add('Hood2', 'Hood1', 0, 69, -21)
    r.add('Hood3', 'Hood2', -2, 60, -28)
    r.add('Crystal', 'Body', 0, 41, 23)
    r.add('HealTip', 'Crystal', .7, 65.8, 25.3)
    x, y, z = r.v.T
    u = abs(x)
    hood = smooth(-z, 8, 16) * smooth(y, 58, 68)
    hood = np.maximum(hood, smooth(-z, 22, 27)*smooth(y, 37, 44))
    knot = np.maximum(smooth(-z, 17, 26), smooth(y, 73, 62))
    tail = smooth(y, 66, 54)
    r.paint('Hood1', hood*(1-knot))
    r.split('Hood2', 'Hood3', hood*knot, tail)
    head = (1-hood)*smooth(y, 58.5, 65)
    gem = smooth(z+4.4*smooth(y, 40, 46)*smooth(y, 62, 54), 16, 20.5)*smooth(y, 32, 35)
    r.split('Neck', 'Flower', head*(1-gem), smooth(y, 84, 89)*smooth(z, 4, 9))
    # Hands wrap around the crystal mounting. They share its transform.
    r.paint('Crystal', gem)
    body = (1-gem)*(1-head-hood)
    arm = smooth(z, 8, 15)*smooth(y, 37, 40)*smooth(y, 54, 46)
    arm *= smooth(u+.5*z, 12, 16)
    for s, suffix in [(-1, 'R'), (1, 'L')]:
        r.add('Shoulder'+suffix, 'Body', s*10, 53, 6)
        r.add('Elbow'+suffix, 'Shoulder'+suffix, s*13, 41, 10)
        r.add('Wrist'+suffix, 'Elbow'+suffix, s*6, 41, 22)
        r.split('Shoulder'+suffix, 'Elbow'+suffix, body*arm*smooth(s*x, -2, 2),
                smooth(44-y+z, 9, 17))
    cloth = smooth(y, 53, 34)
    r.paint('Body', body*(1-arm)*(1-cloth))
    anchors = [(-19, 4), (-9, -12), (0, 10), (9, -12), (19, 4)]
    d = r.v[:, None, [0, 2]] - np.array(anchors)
    nearest = np.exp(-(d*d).sum(axis=-1)/85)
    columns = nearest / nearest.sum(axis=1, keepdims=True)
    robe = Fabric(r, 'Robe', 'Body', anchors, [46, 31, 16], body*(1-arm)*cloth, columns)
    r.skin(1)
    return robe


def sample(r, clip, t):
    heal = clip.startswith('heal')
    travel = clip in ('walk', 'heal_walk')
    phase = t*2*np.pi / (30 if heal else 60 if travel else 120)
    if clip == 'stop':
        coast = (1-smooth(t, 0, 14)) - .31*np.sin(t*.25)*np.exp(-t/14)
    else:
        coast = float(travel)
    a, b = np.sin(phase), np.cos(phase)
    pulse = (.5+.5*np.cos(phase))**2 if heal else 0
    lift = 5.3 + (1.45 if heal else 2.45)*a + 1.4*pulse
    roll = -2.4*b - coast*1.6*np.sin(phase*2)
    lean = 1.8 + 8.5*coast - 4.5*pulse
    p = Pose(r, vec(1.3*b, lift, .65*a+coast), orient(3.2*a, lean, roll))
    p.world('Neck', orient(-1.7*a, 4+2*a+coast-7*pulse, roll*.35))
    p.fk('Flower', ry(11*np.sin(phase-.5)))
    for i in range(1, 4):
        lag = phase - i*.61
        p.fk('Hood'+str(i), orient(4*np.sin(lag), 3.4*np.cos(lag)+coast*3.4, 2*b))
    # Articulate both arms toward one socket, preserving the cup's axial silhouette.
    p.fk('Crystal')
    p.p['Crystal'] += vec(-.6*b, .95*b + 4.0*heal + 3.5*pulse+3*coast, 2.6*heal + 1.7*pulse)
    p.r['Crystal'] = orient(2.5*a, -3+1.6*a+7*pulse, -b)
    p.local['Crystal'] = p.r['Body'].T @ p.r['Crystal']
    for s, suffix in [(-1, 'R'), (1, 'L')]:
        wrist = 'Wrist'+suffix
        target = p.p['Crystal'] + p.r['Crystal'] @ (r.rest[wrist] - r.rest['Crystal'])
        pole = vec(.6*s, -1, -.65)
        p.two_link(('Shoulder'+suffix, 'Elbow'+suffix, wrist), target,
                   pole, p.r['Crystal'], pole)
    return p


def build(r):
    robe = anatomy(r)
    for name, ticks in [('idle', 120), ('walk', 60), ('stop', 48), ('heal', 30), ('heal_walk', 30)]:
        r.clip(name, ticks, lambda t: sample(r, name, t))

        def drive(t, col, row):
            move = float(name in ('walk', 'heal_walk'))
            if name == 'stop':
                move = 1-smooth(t, 3, 10)-.55*np.exp(-((t-14)/6)**2)
            open_out = 2+.7*row
            if name.startswith('heal'):
                open_out = open_out + 6*(.5+.5*np.cos(t*2*np.pi/30-row*.83))
            pitch = 7.5*move + np.where(col == 2, -1, 1)*open_out
            roll = (col-2)*open_out*.53
            return np.stack((pitch, roll), axis=-1)

        robe.drape(r.clips[name], name != 'stop', 3.8, drive, .67)
