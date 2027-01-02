"""Iron Duelist. Four independent attacks with a right-handed integrated blade."""
import numpy as np
from kinematics import Pose, align, key, orient, rx, ry, rz, smooth, vec

SIDES = ((-1, 'R'), (1, 'L'))


def anatomy(r):
    r.add('Pelvis', None, 0, 55, 0)
    r.add('Spine', 'Pelvis', 0, 59, .25)
    r.add('Chest', 'Spine', 0, 64, .1)
    r.add('Neck', 'Chest', 0, 72.3, 0)
    r.add('Head', 'Neck', 0, 74.4, .45)
    r.add('Crest', 'Head', 0, 80, 1)
    for s, suffix in SIDES:
        r.add('Thigh'+suffix, 'Pelvis', s*4.6, 55, .4)
        r.add('Shin'+suffix, 'Thigh'+suffix, s*7, 35, 1.65)
        r.add('Ankle'+suffix, 'Shin'+suffix, s*8.6, 8, .45)
        r.add('Clavicle'+suffix, 'Chest', s*3, 69, -.3)
        r.add('Arm'+suffix, 'Clavicle'+suffix, s*9.3, 70.1, -.6)
        r.add('Forearm'+suffix, 'Arm'+suffix, s*16.3, 62.7, -.7)
        r.add('Wrist'+suffix, 'Forearm'+suffix, s*26.1, 52.3, .15)
    r.add('BladeBase', 'WristR', -29.8, 48.5, 1.15)
    r.add('BladeTip', 'BladeBase', -60.6, 15.5, 13.2)
    r.add('Shield', 'WristL', 32, 45, 5)
    x, y, z = r.v.T
    u = abs(x)
    arm = smooth(u, 5, 9.5) * smooth(u+(y-55)*.32, 11, 14)
    # The outer edge of the shield extends below hip level.
    arm = np.maximum(arm, smooth(u, 15, 20))
    arm *= smooth(y-u*.77, 73, 68)
    leg = (1-arm) * smooth(y, 58.2, 50)
    trunk = 1-arm-leg
    for s, side in SIDES:
        side_mask = smooth(x*s, -2, 2)
        w = leg*side_mask
        boot = smooth(y, 11.5, 5)
        r.paint('Ankle'+side, w*boot)
        r.split('Shin'+side, 'Thigh'+side, w*(1-boot), smooth(y, 32, 39))
        w = arm*side_mask
        wrist = smooth(u*.7 + (52.3-y)*.71, 16, 20.8)
        if side == 'L':
            wrist = np.maximum(wrist, (x > 27.1) | ((x > 23) & (z > 3.8)))
        r.paint('Wrist'+side, w*wrist)
        elbow = smooth(u*.69+(62.7-y)*.72, 8.3, 14.3)
        r.paint('Forearm'+side, w*(1-wrist)*elbow)
        r.split('Clavicle'+side, 'Arm'+side, w*(1-wrist)*(1-elbow),
                smooth(u*.85+(70.1-y)*.52, 4.8, 10.1))
    neck = smooth(y-u*.25, 70.9, 74.7)
    r.split('Neck', 'Head', trunk*neck, smooth(y, 72, 76))
    spine = smooth(y, 56, 61.5)
    r.paint('Pelvis', trunk*(1-neck)*(1-spine))
    r.split('Spine', 'Chest', trunk*(1-neck)*spine, smooth(y, 60, 67))
    r.skin(1)


# Each line gives time, azimuth, elevation, elbow opening plane, elbow flex,
# wrist flexion and pronation. All angles are in degrees. The blade direction
# is the first two angles, with elbow and wrist rolled around its long axis.
GUARD = (-19, 14, 38, 58, 24, 13)
LUNGE = (9, -11, 34, 20, -7, 0)
BLADE = {
    'charged': [
        (0, *GUARD), (8, -23, 8, 40, 62, 22, 14), (16, -18, 19, 38, 59, 27, 11),
        (25, -28, 12, 45, 66, 25, 14), (33, -40, 32, 53, 78, 35, 12),
        (45, -31, 94, 36, 82, 50, 5), (56, -18, 133, 18, 81, 48, 0),
        (65, -17, 137, 16, 80, 49, 0), (74, -22, 150, 21, 86, 54, -3),
        (78, -21, 142, 20, 70, 47, -5), (81, -12, 93, 21, 42, 33, -3),
        (84, 8, -9, 29, 13, 1, 2), (87, 13, -32, 48, 24, -23, 6),
        (92, 12, -24, 47, 28, -22, 5), (102, *LUNGE)],
    'rise': [
        (0, *GUARD), (10, -14, 22, 37, 55, 27, 12), (18, -25, 11, 42, 60, 21, 17),
        (30, -28, 28, 48, 70, 32, 24), (43, -66, 2, 47, 61, 10, 52),
        (57, -105, -28, 5, 43, -8, 77), (69, -113, -29, -7, 40, -8, 79),
        (76, -116, -31, -15, 32, -15, 80), (80, -86, -49, -19, 19, -20, 82),
        (82, -38, -40, -10, 15, -16, 77), (84, 8, -12.5, 12, 12, -2, 59),
        (88, 24, 47, 39, 49, 20, 41), (93, 23, 42, 35, 55, 18, 35),
        (102, *LUNGE)],
    'cut': [
        (0, *LUNGE), (6, 6, -7, 35, 27, -9, 4), (15, -21, 12, 49, 57, 14, 24),
        (28, -97, 23, 69, 66, 29, 27), (38, -121, 21, 76, 62, 34, 21),
        (42, -116, 19, 76, 47, 30, 21), (45, -64, 12, 74, 20, 12, 19),
        (48, 19, -12, 75, 12, 2, 13), (51, 91, -20, 76, 28, -1, 8),
        (55, 111, -24, 71, 40, -3, 4), (62, 106, -22, 69, 44, -7, 4),
        (77, 49, -19, 57, 48, -9, 8), (92, -15, -22, 41, 38, -8, 12),
        (110, -23, 19, 35, 57, 28, 14), (123, *GUARD)],
    'reverse': [
        (0, *LUNGE), (7, 4, 4, 37, 29, 1, -6), (19, 56, 39, 54, 68, 20, -68),
        (29, 100, 34, 72, 79, 10, -121), (38, 113, 25, 74, 84, 10, -138),
        (42, 109, 21, 73, 72, 9, -140), (45, 66, 11, 73, 47, 7, -139),
        (48, -19, -13, 71, 24, -8, -143), (51, -86, -21, 67, 25, -12, -144),
        (55, -121, -17, 56, 25, -12, -140), (61, -124, -13, 48, 34, -9, -134),
        (76, -98, -19, 38, 40, -10, -98), (96, -31, -17, 36, 52, -9, -29),
        (112, -15, 20, 40, 61, 27, 12), (123, *GUARD)],
}

# Root shift, drop, drive, pelvis yaw, chest yaw, forward lean, side bend.
READY = (0, -4.4, 0, 12, -6, 9, 0)
STRIKE = (-1, -9, 6.5, 27, 37, 22, 3)

TORSO = {
    'charged': [(32, 0, -6, -1, 9, -21, 9, -3), (49, 2, -4, -3, 0, -27, -3, -6),
                (63, 2, -4.5, -4, -3, -26, -6, -5), (74, 3, -8, -5, -6, -31, -9, -7),
                (79, 0, -6, 1, 19, 2, 5, 0), (85, -2, -10, 8, 31, 39, 31, 8),
                (90, -1, -10.4, 7, 29, 41, 32, 8), (102, *STRIKE)],
    'rise': [(32, 0, -6, -1, 9, -17, 10, -2), (51, 2, -8, -3, 1, -31, 16, 10),
             (70, 2, -11, -5, -7, -39, 24, 14), (77, 1, -12, -4, -2, -38, 25, 15),
             (81, -1, -10, 2, 24, -6, 23, 13), (85, -3, -6, 6, 35, 38, 12, 4),
             (90, -2, -5, 5, 31, 46, 3, -6), (102, *STRIKE)],
    'cut': [(0, *STRIKE), (7, -2, -11, 6, 26, 34, 23, 3),
            (28, 3, -7, -4, -6, -36, 8, 3), (38, 4, -9, -5, -12, -48, 7, 5),
            (43, 0, -8, 0, 12, -25, 10, 4), (48, -3, -9, 6, 34, 34, 17, -2),
            (54, -2, -10, 6, 42, 69, 21, -6), (62, -2, -10, 5, 39, 64, 22, -6),
            (83, 1, -6, 0, 19, 12, 12, 3), (104, 0, -4, -1, 10, -9, 7, 2), (123, *READY)],
    'reverse': [(0, *STRIKE), (9, -2, -9, 5, 27, 38, 19, 4),
                (30, -3, -8, 3, 37, 56, 9, -5), (39, -2, -9, 4, 41, 63, 12, -9),
                (44, -2, -7, 2, 25, 48, 13, -5), (49, 1, -8, 1, -1, -9, 20, 4),
                (55, 3, -10, -2, -10, -43, 23, 13), (64, 3, -9, -3, -9, -40, 21, 11),
                (91, -1, -5, -1, 9, -12, 11, 2), (112, 0, -4, 0, 12, -4, 7, -1),
                (123, *READY)],
}

# Shoulder-to-shield azimuth, elevation, elbow bend, shield yaw and tilt.
REST = (20, -24, 65, 16, -4)
OPEN = (110, -32, 43, 62, -18)
GUARD_ARM = {
    'charged': [(0, *REST), (12, 17, -20, 63, 12, -6), (29, -13, -4, 60, 1, 1),
                (54, -12, 1, 57, -6, 6), (74, -7, 3, 55, -4, 9),
                (82, 74, -16, 52, 41, -7), (88, 123, -31, 34, 75, -24), (102, *OPEN)],
    'rise': [(0, *REST), (15, 25, -28, 63, 17, -3), (32, -9, 0, 53, 0, 0),
             (61, -12, 6, 54, -8, -2), (76, -7, 10, 57, -9, 8),
             (84, 86, -31, 50, 58, -19), (91, 126, -38, 46, 78, -25), (102, *OPEN)],
    'cut': [(0, *OPEN), (21, 24, -19, 60, 21, -8), (38, -18, -8, 59, -14, 2),
            (45, 56, -31, 61, 49, -7), (52, 147, -35, 37, 84, -19),
            (66, 144, -39, 45, 78, -23), (89, 39, -28, 67, 28, -3), (123, *REST)],
    'reverse': [(0, *OPEN), (23, 134, -35, 50, 67, -22), (40, 136, -39, 53, 71, -18),
                (48, 49, -34, 64, 31, -11), (56, -10, -9, 61, -2, 0),
                (70, -5, -16, 64, 0, -4), (97, 24, -28, 66, 21, -6), (123, *REST)],
}


def feet(p, s, side, at, lift, heel, yaw):
    ankle = 'Ankle'+side
    foot = orient(yaw, heel)
    # Toe roll lifts the ankle as the rear leg extends.
    target = vec(10*s, 8+lift, at)
    pivot = vec(0, -8, 10 if heel > 0 else -5)
    target += (ry(yaw)-foot) @ pivot
    sole = p.rig.v[(p.rig.v[:, 1] < 4) & (s*p.rig.v[:, 0] > 0)]
    target[1] = lift - ((sole - p.rig.rest[ankle]) @ foot[1]).min()
    p.two_link(('Thigh'+side, 'Shin'+side, ankle), target, ry(yaw) @ vec(0, 0, 1),
               foot, vec(0, 0, 1))


def arms(p, blade, shield):
    az, elev, plane, bend, flex, twist = blade
    sword = orient(az, -elev, -plane)
    p.fk('ClavicleR', orient(-1, 0, -np.clip((elev-40)*.10, 0, 11)))
    p.fk('ClavicleL', ry(-4))
    az, elev, opening, yaw, tilt = shield
    guard = orient(az, -elev, 37)
    for s, side in SIDES:
        upper = 'Arm'+side
        fore = 'Forearm'+side
        hand = 'Wrist'+side
        rest = p.rig.rest
        axis = vec(0, 0, 1)
        if s < 0:
            up = sword @ rx(flex+bend)
            low = sword @ rx(flex)
            wrist = sword @ rz(twist) @ align(rest['BladeTip'] - rest['BladeBase'], axis)
        else:
            up = guard @ rx(opening*.59)
            low = guard @ rx(-opening*.41)
            wrist = orient(yaw, tilt, -10)
        p.world(upper, up @ align(rest[fore]-rest[upper], axis))
        p.world(fore, low @ align(rest[hand]-rest[fore], axis))
        p.world(hand, wrist)


def sample(rig, clip, t):
    lunge = clip in ('charged', 'rise')
    loop = clip in ('idle', 'walk')
    walk = clip == 'walk'
    cycle = t * 2*np.pi / (40 if walk else 144)
    a, b = np.sin(cycle), np.cos(cycle)
    if loop:
        body, blade, shield = vec(*READY), vec(*GUARD), vec(*REST)
        if walk:
            body += vec(-2*a, -1.5*np.cos(2*cycle), .45*a, 11*b-12, -12*b+4, 4, 3*a)
            blade += vec(-5*b, -9*b-7, 4*a, 5*b, -3*a, 4*b)
            shield += vec(-6*b, 9*b-3, -4*b, 5*a, -2*b)
        else:
            body += vec(.6*b, .52*a, -.5*b, -1.6*b, 2.5*b, -.95*a, -.6*b)
            blade += vec(2*b, 3*a, a, 1.5*b, a, 1.5*b)
            shield += vec(1.3*a, 1.6*a, -b, -.9*b, a)
    else:
        body = key(t, TORSO[clip])
        blade = key(t, BLADE[clip])
        shield = key(t, GUARD_ARM[clip])
        if lunge and t < 32:
            body = key(t, [(0, *READY), (5, -2, -3.4, 1, -1, 4, 12, 4),
                           (11, 1, -6, 0, -13, 9, 10, 0), (16, 2, -5, -.5, -12, 7, 11, -3),
                           (21, 2, -3.5, 1, 3, -3, 12, -4), (26, -1, -6.5, -.1, 13, -12, 10, 0),
                           TORSO[clip][0]])
    x, drop, drive, hips, turn, lean, bank = body
    p = Pose(rig, vec(x, drop, drive), orient(hips, lean*.18, bank*.21))
    p.world('Spine', orient((turn+hips)*.5, lean*.61, bank*.6))
    p.world('Chest', orient(turn, lean, bank))
    p.world('Neck', orient(turn*.48, lean*.61, bank*.55))
    p.world('Head', orient(turn*.18, lean*.23+3, bank*.21))
    arms(p, blade, shield)
    for s, side in SIDES:
        z, lift, heel, yaw = -11.8*s, 0, 0, 14*s
        if walk or (lunge and t < 30):
            # Two 15-tick steps. Each has ten advancing ticks and five of arrest.
            step = 20 if walk else 15
            tm = (t + (step if s > 0 else 0)) % (step*2)
            span = 22.35 if walk else 11.8
            f = min((tm % step) / (20 if walk else 10), 1)
            yaw = 7*s if walk else yaw
            z = span*(1-2*f)
            if tm >= step:
                z += 4*span*smooth(f, 0, 1) - 2*span
                lift = (9 if walk else 6.5)*np.sin(np.pi*f)**1.35
                heel = (15+9*np.sin(np.pi*f)-24*smooth(f, .16, .91) if walk
                        else 23*np.sin(np.pi*2*f)*(1-f))
            elif walk:
                heel = -9*(1-smooth(f, 0, .28)) + 15*smooth(f, .68, 1)
        elif not loop:
            power = smooth(t, 76, 86) if lunge else 1-smooth(t, 7, 30)
            z += power*(-6 if s > 0 else 8)
            heel = 29*power if s > 0 else 0
            lift = (3.4*np.sin(np.pi*power) if s < 0 else 0)
            if not lunge:
                yaw += (18 if clip == 'cut' else -16) * smooth(t, 43, 57) * (1-smooth(t, 69, 96))
        feet(p, s, side, z, lift, heel, yaw)
    return p


def build(r):
    anatomy(r)
    for name, ticks in [('idle', 144), ('walk', 40), ('charged', 102), ('rise', 102),
                        ('cut', 123), ('reverse', 123)]:
        r.clip(name, ticks, lambda t: sample(r, name, t))
