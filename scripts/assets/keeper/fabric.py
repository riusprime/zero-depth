"""Damped, coupled cloth strips. Simulate offline, then write ordinary FK rotations."""
import numpy as np
from kinematics import orient


class Fabric:
    def __init__(self, rig, name, pin, anchors, rows, weight, columns=None):
        self.name, self.pin = name, pin
        self.n, self.m = len(anchors), len(rows)
        self.bones = []
        if columns is None:
            # Interpolate between adjacent strips across the cloth.
            q = np.interp(rig.v[:, 0], np.array(anchors)[:, 0], np.arange(self.n))
            columns = np.maximum(0, 1-abs(q[:, None]-np.arange(self.n)))
        depth = np.interp(-rig.v[:, 1], -np.array(rows), np.arange(self.m))
        for i, (x, z) in enumerate(anchors):
            prev, strip = pin, []
            for j, y in enumerate(rows):
                bone = name+chr(65+i)+str(j+1)
                rig.add(bone, prev, x, y, z)
                rig.paint(bone, weight * columns[:, i] * np.maximum(0, 1-abs(depth-j)))
                prev = bone
                strip.append(bone)
            self.bones.append(strip)
        self.anchors = np.array([rig.rest[strip[0]]-rig.rest[pin] for strip in self.bones])

    def drape(self, poses, loop, breeze, drive, strength=1):
        """Pendulum response in pitch and roll, driven by anchor acceleration.

        Rows follow their upstream neighbour. Lateral springs share a fraction of
        each fold between strips. Wind and travel are in the attachment frame.
        """
        length = len(poses)-1
        rotations = np.array([p.r[self.pin] for p in poses])
        points = np.array([p.p[self.pin] for p in poses])[:, None, :]
        anchor = points + np.einsum('tij,kj->tki', rotations, self.anchors)
        accel = np.diff(np.concatenate(([anchor[-2] if loop else anchor[0]],
                                        anchor, [anchor[1] if loop else anchor[-1]])), n=2, axis=0)
        local = np.einsum('tji,tkj->tki', rotations, accel)
        # World gravity in the pin frame. Keep some of the designed flare.
        gravity = rotations[:, 1]
        inertial = np.stack((local[:, :, 2], -local[:, :, 0]), axis=-1)
        inertial = 24 * np.tanh(inertial * 2.4)
        weight = np.stack((gravity[:, 2], -gravity[:, 0]), axis=-1)
        forces = inertial * strength + weight[:, None, :] * 30
        col = np.arange(self.n)[:, None]
        row = np.arange(self.m)[None, :]
        bend = np.zeros((self.n, self.m, 2))
        speed = np.zeros_like(bend)
        rate = (.051 - .005*row)[..., None]
        # Prime at least two seconds for a seamless periodic solution.
        first = -int(np.ceil(125/length))*length if loop else -70
        for t in range(first, length+1):
            k = t % length if loop else max(t, 0)
            phase = np.pi*2 * (k/length if loop else k/110)
            target = np.zeros_like(bend)
            target[:, :, 0] = (breeze*(np.sin(phase*2 - .83*col - .6*row)
                                + .55*np.cos(phase*3 + 1.15*col - .35*row)))
            target[:, :, 1] = breeze*.65*np.cos(phase+.94*col-.62*row)
            target += drive(k, col, row)
            load = forces[k, :, None, :] if loop or t >= 0 else weight[k] * 30
            pull = target + load
            pull[:, 1:] = pull[:, 1:]*.45 + bend[:, :-1]*.76
            lateral = np.diff(bend, n=2, axis=0, prepend=bend[:1], append=bend[-1:])
            speed += rate*(pull-bend) + .015*lateral - .225*speed
            bend += speed
            if t < 0:
                continue
            p = poses[t]
            for i, strip in enumerate(self.bones):
                for j, bone in enumerate(strip):
                    pitch, roll = bend[i, j]
                    p.world(bone, rotations[k] @ orient(0, pitch, roll))
        if loop:
            # The exact duplicate frame protects long-held loops from roundoff.
            for strip in self.bones:
                for bone in strip:
                    poses[-1].world(bone, poses[0].r[bone])
