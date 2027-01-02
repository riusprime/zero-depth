"""Bearer with fixed plant contact, free shoulder, staff and two separate cloth grids."""
import numpy as np
from kinematics import Pose, key, orient, rx, rz, smooth, vec
from fabric import Fabric

SIDES = ((-1, 'R'), (1, 'L'))


def anatomy(r):
    r.add('Pelvis', None, 0, 40, 2)
    r.add('Spine', 'Pelvis', 0, 45, 3)
    r.add('Chest', 'Spine', 0, 50, 3.5)
    r.add('Head', 'Chest', 1, 60, 9.5)
    for s, suffix in SIDES:
        r.add('Thigh'+suffix, 'Pelvis', 7*s, 40, 2)
        r.add('Shin'+suffix, 'Thigh'+suffix, 10*s, 25, 4)
        r.add('Ankle'+suffix, 'Shin'+suffix, 12*s, 7, .8)
        r.add('Shoulder'+suffix, 'Chest', 14*s, 60, 1)
        r.add('Elbow'+suffix, 'Shoulder'+suffix, 20*s, 46, 3)
        r.add('Hand'+suffix, 'Elbow'+suffix, 24 if s > 0 else -20, 47 if s > 0 else 34, 16 if s > 0 else 7)
    r.add('Staff', 'HandL', 24, 47, 16)
    r.add('PoleBase', 'Staff', *FOOT)
    r.add('PoleTip', 'Staff', 26.1, 92.7, 16)
    r.add('Cloth', 'Staff', 42.5, 76.4, 16.4)
    x, y, z = r.v.T
    u = abs(x)
    # The butt of the pole comes close to a boot without sharing its weight.
    pole = ((x > 17.4) & (x+z > 31) & (z > 9.7)) | ((y > 69) & (x > 18) & (z > 12))
    staff = pole * (1-smooth(y, 36, 41)*smooth(y, 58, 53)*smooth(z, 14, 8))
    flag = staff * smooth(x, 30, 33) * smooth(y, 76.8, 73)
    banner = Fabric(r, 'Banner', 'Cloth', [(34, 16), (43, 16), (52, 16)],
                    [76, 62, 49, 36], flag)
    r.paint('Staff', staff-flag)
    r.add('BannerTopL', 'Cloth', 33.4, 76.4, 16.4)
    r.add('BannerTopR', 'Cloth', 52.3, 76.4, 16.4)
    r.add('BannerHemL', 'BannerA4', 34.7, 26.4, 16.5)
    r.add('BannerHemC', 'BannerB4', 46.3, 19.3, 16.5)
    r.add('BannerHemR', 'BannerC4', 55.8, 26.5, 16.5)
    red, green, blue = r.color.T
    teal = (green > red*1.12) & (blue > red*1.09)
    cloak = teal & (z < 5) & ~pole
    # Vote across coincident UV splits before diffusing at the seam.
    _, ids = np.unique(r.v, axis=0, return_inverse=True)
    ids = ids.ravel()
    cloak = (np.bincount(ids, weights=cloak)*2 >= np.bincount(ids))[ids]
    # The source elbow is welded to the cloak. Pin that patch and spread
    # its pull around the seam, keeping the outer hem free.
    tack = smooth(-x, 13, 21)*smooth(z, -13, -5)*smooth(y, 19, 38)
    cloth = cloak * smooth(y, 62, 48) * (1-tack)
    cape = Fabric(r, 'Cape', 'Chest', [(-29, -5), (-16, -9), (-4, -11), (8, -11), (20, -7)],
                  [55, 43, 31, 18], cloth)
    r.paint('Chest', cloak-cloth)
    body = 1.0-staff-cloak
    arm = smooth(u, 11, 17) * smooth(y, 26, 34)
    arm = np.maximum(arm, smooth(-x, 14, 18)*smooth(y, 20, 26))
    arm *= smooth(y, 69, 61)
    legs = (1-arm) * smooth(y, 45, 36)
    for s, suffix in SIDES:
        w = body*smooth(s*x, -2, 2)
        boot = smooth(y, 13, 6)
        r.paint('Ankle'+suffix, w*legs*boot)
        r.split('Shin'+suffix, 'Thigh'+suffix, w*legs*(1-boot), smooth(y, 21, 29))
        wrist = smooth(z, 5, 14) if s > 0 else smooth(y, 40, 34)
        r.paint('Hand'+suffix, w*arm*wrist)
        r.split('Shoulder'+suffix, 'Elbow'+suffix, w*arm*(1-wrist),
                smooth(51-y+z*.5, 1, 10))
    core = body*(1-arm-legs)
    head = smooth(y, 57, 65)*smooth(z, 3, 10)*smooth(u, 12, 8)
    r.paint('Head', core*head)
    upper = smooth(y, 42, 52)
    r.split('Pelvis', 'Spine', core*(1-head)*(1-upper), smooth(y, 38, 46))
    r.paint('Chest', core*(1-head)*upper)
    r.skin(1)
    return cape, banner


# Body shift and crouch, torso turn, lean, lateral bend, right-hand counterweight.
IDLE = (0, -2.7, 0, 4, 2, 0, -4)
BRACE = (1.4, -5, 1.6, -15, 11, -3, -17)
BODY = {
    'plant': [(0, *IDLE), (17, -2, -5, -1, 11, 7, 4, -14), (41, -4, -1.6, -2, 18, -6, 8, -29),
              (52, -1, -2, -1, 6, 0, 4, -23), (60, *BRACE)],
    'sweep': [(0, *BRACE), (10, 1, -7, 2, -12, 13, -4, -20),
              (27, -3, -3, -3, 24, -2, 9, -35), (45, -4, -5, -3, 34, 3, 10, -42),
              (54, -2, -4, 0, 14, 8, 8, -32), (60, 3, -8, 6, -34, 20, -7, 8),
              (70, 4, -8, 4, -44, 18, -10, 25), (82, 3, -7, 3, -37, 13, -8, 18),
              (111, -2, -4, 0, 12, 6, 2, -14), (132, 0, -3, 0, 3, 1, 0, -4), (144, *IDLE)],
    'stagger': [(0, *BRACE), (7, -4, -5, -3, 19, -11, 11, -33), (17, -4, -10, -4, 22, 6, 12, 7),
                (30, -2, -10, -3, 14, 18, 8, -8), (49, 1, -8, -2, 7, 13, 4, -10),
                (76, 0, -2, .5, 4, 0, -1, -6), (84, *IDLE)],
}

# Grip in character space followed by staff yaw, forward tilt, and roll.
CARRY = (24, 52, 17, -7, 4, -3)
# The bronze ferrule's outside corner contacts the warning centre. Derive
# the grip from the contact and lean, rather than trying to aim a loose pole.
FOOT = vec(25.6, .5, 18.4)
LEAN = (0, 12, -20)
PLANT = (*(vec(0, 0, 12.36)-orient(*LEAN) @ (FOOT-vec(24, 47, 16))), *LEAN)
POLE = {
    'plant': [(0, *CARRY), (14, 22, 48, 16, -12, 5, 0), (33, 23, 62, 12, -9, -7, -8),
              (46, 24, 68, 14, -5, -4, -9), (53, 19, 62, 18, -3, 7, -15), (60, *PLANT)],
    'sweep': [(0, *PLANT), (11, *PLANT), (28, 27, 60, 13, -24, -14, -21),
              (47, 30, 56, 6, -9, -22, -32), (54, 33, 54, 13, -5, 4, -28),
              (57, 30, 47, 28, -1, 58, -16), (60, 23, 43, 42, -8, 103, 1),
              (65, 16, 44, 36, -34, 92, 14), (73, 15, 52, 31, -42, 63, 23),
              (86, 18, 51, 29, -39, 44, 20),
              (113, 26, 52, 16, -5, -4, -7), (134, 24, 53, 18, -7, 4, -2),
              (144, *CARRY)],
    'stagger': [(0, *PLANT), (8, 26, 56, 13, -15, -16, -21), (23, 26, 47, 12, -8, 15, -19),
                (40, 25, 44, 16, -10, 25, -12), (67, 25, 51, 15, -6, 9, -3), (84, *CARRY)],
}


def sample(r, clip, ticks, t):
    phase = t*2*np.pi/ticks
    a, b = np.sin(phase), np.cos(phase)
    walk = clip == 'walk'
    if clip in BODY:
        body, pole = key(t, BODY[clip]), key(t, POLE[clip])
    elif walk:
        body = vec(*IDLE) + vec(-2*a, -.9*np.cos(phase*2)-1.4, 0, -8*b, 5, 3*a, 17*b)
        pole = vec(*CARRY) + vec(a, -1.7*np.cos(phase*2), 4*b, 4*a, 5*b, -3*a)
    elif clip == 'hold':
        shock = np.exp(-t/8)*np.sin(.41*t)*(1-smooth(t, 26, ticks))
        body = vec(*BRACE) + vec(.62*a, .65*a-2*shock, .3*a, 2*a, a+6*shock, -a, -2*a)
        pole = vec(*PLANT)
    elif clip == 'stop':
        body = key(t, [(0, 0, -5, 1, -5, 9, 0, 13), (8, 1, -7, 2, -6, 13, -4, -15),
                       (24, -1, -2, -1, 6, -1, 2, -3), (48, *IDLE)])
        pole = key(t, [(0, 24, 50, 21, -6, 7, -3), (11, 25, 48, 22, -6, 14, 0),
                       (27, 23, 53, 15, -8, 1, -4), (48, *CARRY)])
    else:
        body = vec(*IDLE) + vec(.55*b, .52*a, -.3*b, 1.5*b, -a, -.7*b, 1.2*a)
        pole = vec(*CARRY) + vec(b, .8*a, .5*b, 2*b, a, b)
    x, drop, drive, turn, lean, tilt, swing = body
    p = Pose(r, vec(x, drop, drive), orient(-turn*.55 if walk else turn*.44, lean*.18, tilt*.2))
    p.world('Spine', orient(turn*.7, lean*.6, tilt*.5))
    p.world('Chest', orient(turn, lean, tilt))
    p.world('Head', orient(turn*.48, lean*.68, tilt*.5))
    for sign, side in SIDES:
        z, lift, heel = 0, 0, 0
        if walk:
            time = (t + (22 if sign > 0 else 0)) % 44
            f = time % 22 / 22
            z = 14.85*(1-2*f)
            if time >= 22:
                z += 29.7*(2*smooth(f, 0, 1)-1)
                lift = 7*np.sin(np.pi*f)**1.4
                heel = 15-24*smooth(f, 0, 1)
            else:
                heel = -9+9*smooth(f, 0, .23)+15*smooth(f, .7, 1)
        ankle = 'Ankle'+side
        target = r.rest[ankle]+vec(0, lift, z)
        foot = rx(heel)
        if walk:
            sole = r.v[(r.v[:, 1] < 4) & (r.v[:, 0]*sign > 0) & (r.v[:, 0]+r.v[:, 2] < 31)]
            target[1] = lift - ((sole - r.rest[ankle]) @ foot[1]).min()
        p.two_link(('Thigh'+side, 'Shin'+side, ankle), target, vec(.24*sign, 0, 1), foot,
                   vec(.24*sign, 0, 1))
    p.fk('ShoulderR', orient(0, swing*.25, -5))
    p.fk('ElbowR', rx(-7+swing*.54))
    p.fk('HandR', rz(swing*.24))
    p.two_link(('ShoulderL', 'ElbowL', 'HandL'), pole[:3], vec(.4, -1, -.8),
               orient(*pole[3:]), vec(.4, -1, -.8))
    return p


def hem_contact(r, cape, poses):
    # Limit the hem against the ground before baking. Check each strip's lowest
    # source vertices, share lift with the neighbours to avoid a single kink.
    hem = (r.v[:, 1] < 14) & (r.W['CapeA4']+r.W['CapeB4']+r.W['CapeC4']
                            +r.W['CapeD4']+r.W['CapeE4'] > .5)
    for p in poses:
        lift = []
        for strip in cape.bones:
            bottom = strip[-1]
            v = r.v[hem & (r.W[bottom] > .25)]
            pin = p.p[strip[0]]
            end = (v-r.rest[bottom]) @ p.r[bottom].T + p.p[bottom] - pin
            reach = np.linalg.norm(end[:, 1:], axis=1)
            contact = np.arccos(np.clip((pin[1]-.65)/reach, 0, 1))
            deviation = np.arctan2(-end[:, 2], -end[:, 1])
            delta = np.where(reach > pin[1]-.65, contact-deviation, 0)
            lift.append(max(0., float(np.degrees(delta.max()))))
        for i, strip in enumerate(cape.bones):
            spread = max(a * .68**abs(j-i) for j, a in enumerate(lift))
            for bone in strip:
                p.world(bone, rx(spread) @ p.r[bone])


def build(r):
    cape, banner = anatomy(r)
    for name, ticks in [('idle', 120), ('walk', 44), ('stop', 48), ('plant', 60), ('hold', 216),
                        ('sweep', 144), ('stagger', 84)]:
        r.clip(name, ticks, lambda t: sample(r, name, ticks, t))
        loop = name in ('idle', 'walk', 'hold')

        def drive(t, col, row):
            move = float(name == 'walk')
            if name == 'stop':
                move = 1-smooth(t, 1, 12)-.4*np.exp(-((t-14)/6)**2)
            drag = 7+11*move + row*.55 + max(0, -r.clips[name][t].p['Pelvis'][1]+37)*1.3
            drift = np.sin(col*1.6 + t*np.pi*2/ticks - row*.75)
            return np.stack((drag+3*drift, (col-2)*1.45+drift), axis=-1)

        def wind(t, col, row):
            phase = t*np.pi*2/ticks - col*.75 - row*.8
            trail = 14 if name == 'walk' else 0
            if name == 'stop':
                trail = 14*(1-smooth(t, 2, 14))
            return np.stack((trail + 3 + 4*np.sin(phase), 3+2*np.sin(phase)), axis=-1)

        cape.drape(r.clips[name], loop, 2.5, drive, .85)
        hem_contact(r, cape, r.clips[name])
        banner.drape(r.clips[name], loop, 6, wind, 1.4)
        for p in r.clips[name]:
            for side in 'LCR':
                p.fk('BannerHem'+side)
