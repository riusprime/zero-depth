"""Cut the three region guardians into articulated regions and bake GLB clips.

Run from the project root with Python, SciPy and NumPy. Uses the original
Tripo atlas and topology. Cuts are skin islands with a shared seam so a
mallet can swing independently without opening cracks in the elbow.
"""
import json
import struct
from math import sin, cos, pi, tau
from pathlib import Path

import numpy as np
from scipy.sparse import coo_matrix
from scipy.spatial.transform import Rotation

ATTACKS = {
    "graftheart": ["thorn_lance", "petal_fan", "seed_snare", "root_fork"],
    "tollmaster": ["mallet_drop", "bell_sweep", "resonance", "mallet_cascade"],
    "silk_leviathan": ["broadside", "cargo_rain", "mooring", "crosswind"],
}
COMMON = ["idle", "walk", "stagger", "roar", "rise", "flinch", "shielded", "death"]
HEIGHT = {"graftheart": 3.1, "tollmaster": 3.45, "silk_leviathan": 1.95}


def smooth(x):
    x = min(1., max(0., x))
    return x*x*(3-2*x)


class Guardian:
    def __init__(self, name):
        self.name = name
        raw, = Path("art_raw/biome_enemies/tripo-out").glob(name.replace("_", "-") + "-*/model.glb")
        data = raw.read_bytes()
        n, = struct.unpack_from("<I", data, 12)
        self.doc = j = json.loads(data[20:20+n])
        assert len(j["nodes"]) == len(j["meshes"]) == 1
        self.binary = bytearray(data[n+28:])
        prim, = j["meshes"][0]["primitives"]
        attrs = prim["attributes"]
        self.indices = self.read(prim["indices"]).reshape(-1, 3)
        p = self.read(attrs["POSITION"]).reshape(-1, 3)
        normals = self.read(attrs["NORMAL"]).reshape(-1, 3)
        for array in (p, normals):
            array[:, [0, 2]] = array[:, [2, 0]]
            array[:, 0] *= -1
        p -= p.min(0)
        p -= np.ptp(p, 0) * [.5, 0, .5]
        p *= HEIGHT[name] / np.ptp(p[:, 1])
        self.dim = np.ptp(p, 0)
        for key, v in (("POSITION", p), ("NORMAL", normals)):
            acc = j["accessors"][attrs[key]]
            acc.update(min=v.min(0).tolist(), max=v.max(0).tolist())
        self.pts = p / self.dim
        self.labels = np.zeros(len(p), int)
        self.joints = {}
        self.pivots = []
        j.update(nodes=[dict(mesh=0, skin=0, name="Mantle")],
                 scenes=[dict(nodes=[0, 1])], scene=0, animations=[])
        del p, normals, v, array
        self.cut()
        self.skin(attrs)
        for clip in COMMON + ATTACKS[name]:
            self.animate(clip)
        print(name, len(self.indices), "faces", self.dim, len(self.joints), "bones")

    def read(self, index):
        a = self.doc["accessors"][index]
        view = self.doc["bufferViews"][a["bufferView"]]
        dtype = {5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
        offset = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        size = 3 if a["type"] == "VEC3" else 1
        array = np.frombuffer(self.binary, dtype, a["count"] * size, offset)
        return array.copy() if size == 1 else array

    def push(self, v, kind, u16=False):
        a = np.asarray(v, dtype="<u2" if u16 else "<f4")
        views, accessors = self.doc["bufferViews"], self.doc["accessors"]
        views.append(dict(buffer=0, byteLength=a.nbytes, byteOffset=len(self.binary)))
        self.binary.extend(a.tobytes())
        acc = dict(bufferView=len(views)-1, componentType=5123 if u16 else 5126,
                   count=len(a), type=kind)
        if kind == "SCALAR":
            acc.update(min=[float(a.min())], max=[float(a.max())])
        accessors.append(acc)
        return len(accessors)-1

    def bone(self, name, parent, pivot, mask=None):
        pos = np.asarray(pivot) * self.dim
        if parent:
            i = self.joints[parent]
            self.doc["nodes"][i+1].setdefault("children", []).append(len(self.joints)+1)
            offset = pos - self.pivots[i]
        else:
            offset = pos
        self.doc["nodes"].append(dict(name=name, translation=offset.tolist()))
        if mask is not None:
            self.labels[mask] = len(self.joints)
        self.joints[name] = len(self.joints)
        self.pivots.append(pos)

    def skin(self, attrs):
        # Weld UV splits for smoothing only. Diffuse along the actual surface,
        # never across the air gap between an arm and the breastplate.
        _, ix = np.unique(self.pts.round(5), axis=0, return_inverse=True)
        ix = ix.ravel()
        n, m = ix.max()+1, len(self.joints)
        w = np.zeros((n, m))
        np.add.at(w, (ix, self.labels), 1)
        w /= w.sum(1, keepdims=True)
        a = ix[self.indices]
        b = a[:, [1, 2, 0]]
        mat = coo_matrix((np.ones(a.size), (a.ravel(), b.ravel())), shape=(n, n)).tocsr()
        mat += mat.T
        norm = np.maximum(1, np.asarray(mat.sum(1)))
        for _ in range(2 if self.name == "tollmaster" else 4):
            w = .52*w + .48*(mat @ w)/norm
        order = np.argsort(-w, axis=1)[:, :4]
        w = np.take_along_axis(w, order, 1)
        w /= w.sum(1, keepdims=True)
        attrs["JOINTS_0"] = self.push(order[ix], "VEC4", True)
        attrs["WEIGHTS_0"] = self.push(w[ix], "VEC4")
        bind = np.tile(np.eye(4), (m, 1, 1))
        bind[:, 3, :3] = -np.array(self.pivots)
        self.doc["skins"] = [dict(skeleton=1, joints=list(range(1, m+1)),
                                  inverseBindMatrices=self.push(bind, "MAT4"))]
        for joint, count in zip(self.joints, np.bincount(self.labels, minlength=m)):
            if count < 10:
                raise ValueError(f"{joint} has {count} points")

    def animate(self, clip):
        times = np.linspace(0, 1, 41)
        frames = [self.pose(clip, t) for t in times]
        channels, samplers = [], []
        clock = self.push(times, "SCALAR")
        for bone, i in self.joints.items():
            angles = np.array([rot.get(bone, (0, 0, 0)) for rot, _ in frames])
            q = Rotation.from_euler("xyz", angles, degrees=True).as_quat()
            for k in range(1, len(q)):
                if q[k] @ q[k-1] < 0:
                    q[k] *= -1
            targets = [("rotation", q, "VEC4")]
            if i == 0:
                targets.append(("translation", np.array([p for _, p in frames]) + self.pivots[0], "VEC3"))
            for path, values, kind in targets:
                channels.append(dict(sampler=len(samplers), target=dict(node=i+1, path=path)))
                samplers.append(dict(input=clock, output=self.push(values, kind), interpolation="LINEAR"))
        self.doc["animations"].append(dict(name=clip, samplers=samplers, channels=channels))

    def save(self):
        def chunk(data, kind):
            data += b" " * (-len(data) % 4)
            return struct.pack("<I4s", len(data), kind) + data
        self.doc["buffers"] = [dict(byteLength=len(self.binary))]
        data = chunk(json.dumps(self.doc, separators=(",", ":")).encode(), b"JSON")
        data += chunk(bytes(self.binary), b"BIN\0")
        out = Path(f"assets/models/bosses/boss_{self.name}.glb")
        out.write_bytes(struct.pack("<4sII", b"glTF", 2, len(data)+12) + data)

    def cut(self):
        x, y, z = self.pts.T
        a = abs(x)
        bone = self.bone
        bone("body", None, (0, .51, .01))
        if self.name == "graftheart":
            crown = (y > .50 + .39*a) & ((a < .22) | (y > .69))
            bone("calyx", "body", (0, .52, .03), crown)
            bone("crest", "calyx", (0, .77, -.03), crown & (y > .796) & (a < .12))
            for s, suffix in [(-1, "_L"), (1, "_R")]:
                side = x*s > 0
                petals = side & crown & (a > .092 + .042*(y < .79))
                arm = side & ~crown & (a > .135) & (y > .35 - .25*(a > .35))
                arm |= side & (a > .36) & ~crown
                arm &= (a > .32) | (y > .40) | (z > .16)
                bone("petals"+suffix, "calyx", (s*.08, .68, 0), petals)
                bone("branch"+suffix, "body", (s*.10, .49, .03), arm)
                bone("scythe"+suffix, "branch"+suffix, (s*.305, .53, .16), arm & (a > .31))
                bone("hook"+suffix, "scythe"+suffix, (s*.438, .34, .27), arm & (a > .39) & (y < .32))
                for d, key in [(1, "fore"), (-1, "hind")]:
                    leg = side & ~arm & ~crown & (y < .375) & (d*(z+.05) >= 0) & ((a > .074) | (y < .16))
                    bone(key+suffix, "body", (.08*s, .33, .10*d), leg)
                    bone(key+"Foot"+suffix, key+suffix, (.19*s, .20, .29*d), leg & (y < .20))
        elif self.name == "tollmaster":
            bone("spire", "body", (0, .60, 0), (a < .105) & (y > .60))
            # Trace the clearance between the flared casting and the arms.
            # A vertical cut across the waist attached the lip to the mallets,
            # stretching triangles whenever both arms rose to ring the bell.
            seam = np.interp(y, [0., .22, .31, .43, .475, .52, .57, .70, .74],
                              [.232, .22, .21, .17, .16, .133, .125, .128, .26])
            arms = a > seam
            bell = ~arms & (y < .524)
            bone("bell", "body", (0, .516, 0), bell)
            # Only the small suspended weight swings inside the mouth. The
            # flared lower rim dips below the same height at the front/back.
            weight = bell & (y < .138) & (a < .07) & (abs(z) < .20)
            bone("clapper", "bell", (0, .21, 0), weight)
            for s, suffix in [(-1, "_L"), (1, "_R")]:
                side = arms & (s*x > 0)
                bone("axle"+suffix, "body", (.10*s, .57, 0), side)
                bone("elbow"+suffix, "axle"+suffix, (.197*s, .56, .01), side & (y < .524))
                hand = side & (((y < .277) & (a > .262)) | (a > .33))
                bone("mallet"+suffix, "elbow"+suffix, (.294*s, .28, .04), hand)
        else:
            tail = (z < -.239) | ((y > .82) & (a < .355))
            bone("rudder", "body", (0, .70, -.21), tail)
            bone("streamer", "rudder", (.075, .87, -.365), tail & (z < -.36))
            bone("mask", "body", (0, .50, .20), (a < .123) & (z > .216))
            for s, suffix in [(-1, "_L"), (1, "_R")]:
                wing = (s*x > .122) & ~tail
                bone("wing"+suffix, "body", (.119*s, .53, .12), wing)
                bone("sail"+suffix, "wing"+suffix, (.275*s, .53, .092), wing & (a > .276))
                bone("tip"+suffix, "sail"+suffix, (.403*s, .596, .076), wing & (a > .398))
                weight = wing & (a < .308) & (y < .403) & (a > .165)
                bone("cargo"+suffix, "wing"+suffix, (.235*s, .411, .183), weight)

    def pose(self, clip, t):
        attacks = ATTACKS[self.name]
        is_attack = clip in attacks
        idle, walk = float(clip == "idle"), float(clip == "walk")
        loop = idle+walk
        beat = t*tau
        breathe = sin(beat)*loop
        ready = smooth(t/.32)*(1-smooth((t-.35)/.15)) * is_attack
        strike = smooth((t-.352)/.148)*(1-smooth((t-.56)/.29)) * is_attack
        recoil = smooth((t-.525)/.15)*(1-smooth((t-.68)/.31)) * is_attack
        hit = (smooth(t/.145)*(1-smooth((t-.15)/.84))) * (clip == "flinch")
        stun = smooth(t/.26) * (clip == "stagger")
        fall = smooth((t-.095)/.67) * (clip == "death")
        rise = (1-smooth(t/.79)) * (clip == "rise")
        shield = float(clip == "shielded")
        roar = smooth(t/.34)*(1-smooth((t-.62)/.38)) * (clip == "roar")
        tremble = sin(beat*4)*(stun + .55*roar + .5*hit)
        droop = stun + rise + fall
        open_up = roar - shield*.62 - droop*.44
        bank = 4*hit + 7*fall + tremble
        bob = .044*breathe - .17*stun - .45*rise - .67*fall
        lean = -8*ready - 9*hit + 13*strike + 11*stun - 12*roar + 24*fall
        rot = {}
        if self.name == "graftheart":
            fan, trap = clip == "petal_fan", clip == "seed_snare"
            spread = open_up + ready*(.79 if not fan else -.55) + strike*(1.15 if fan else -.21)
            rot["body"] = (lean*.58, 4*breathe + 5*walk*sin(beat), bank*.55)
            rot["calyx"] = (lean*.56 - 4*breathe + 13*strike*trap, -6*breathe, tremble)
            rot["crest"] = (-12*spread + 5*breathe, 0, tremble)
            for s, end in [(-1, "_L"), (1, "_R")]:
                reach = strike*(1. if clip != "thorn_lance" or s < 0 else .22)
                wind = ready*(1. if clip != "thorn_lance" or s < 0 else .33)
                rot["petals"+end] = (5*breathe, s*14*spread, -s*(22*spread + 3*breathe))
                rot["branch"+end] = (-12*wind + 10*reach, -s*(23*reach-9*wind),
                                      s*(30*wind-9*reach+14*open_up+3*breathe))
                rot["scythe"+end] = (-31*reach + 16*recoil + 7*breathe, -19*s*reach,
                                      s*(10*wind-15*shield-9*stun))
                rot["hook"+end] = (15*reach-16*wind, 6*breathe, -s*(13*recoil+6*breathe))
                for d, key in [(1, "fore"), (-1, "hind")]:
                    step = walk*s*d*sin(beat)
                    lift = max(0, walk*s*d*cos(beat))
                    rot[key+end] = (step*17 - lean*.53 + d*5*strike, -s*4*step,
                                    s*(lift*13 + 7*droop - 3*breathe))
                    rot[key+"Foot"+end] = (-step*11+19*lift, 0, -s*(lift*8+9*droop))
            return rot, (walk*.046*sin(beat), bob*.69+.057*walk*(1-cos(beat*2)), .15*strike-.075*ready)
        if self.name == "tollmaster":
            sweep = clip == "bell_sweep"
            ring = clip == "resonance"
            twist = sweep*(47*ready - 49*strike) + 10*walk*sin(beat)
            swing = sin(beat*2)*loop + sin(beat*3)*strike
            rot["body"] = (.43*lean + 3*breathe, twist, bank + 3*breathe)
            rot["spire"] = (lean*.57, -twist*.42, -4*breathe)
            rot["bell"] = (7*breathe + 17*strike - 9*ready, 0, 7*swing+19*ring*strike-5*recoil)
            rot["clapper"] = (-16*breathe-22*strike, 0, -18*swing-21*ring*strike+12*recoil)
            for s, end in [(-1, "_L"), (1, "_R")]:
                active = .24 if clip == "mallet_drop" and s > 0 else 1.
                drive = active*(ready+.44*strike)
                delay = sin(beat-.55*s)*loop
                echo = s*sin((t-.5)*tau*4)*strike*(clip == "mallet_cascade")
                rot["axle"+end] = (0, -s*(20*strike+5*delay), s*(13*drive+10*open_up))
                rot["elbow"+end] = (-47*drive-22*strike+10*delay+11*echo,
                                    4*delay, s*(39*drive-24*strike+18*open_up+9*echo))
                rot["mallet"+end] = (22*drive-20*strike+7*recoil, -s*15*strike,
                                     s*(14*drive-24*strike-7*recoil+7*delay))
            return rot, (walk*.10*sin(beat), bob*1.48 + .26*ready - .19*strike + .08*recoil, 0)
        # A broadside banks to present one flank. For the drop both panniers
        # swing forward together. Mooring fights the ropes in three slow
        # heaves, while the final crosswind winds up across the flight axis.
        rain = clip == "cargo_rain"
        tied = clip == "mooring"
        gust = clip == "crosswind"
        heave = tied*ready*sin(beat*8)
        roll = 9*breathe + (1 if clip == "broadside" else -gust)*(17*ready-17*strike)
        roll += 5.5*heave
        pitch = .46*lean + 4*breathe + rain*(13*ready-17*strike) + 6*heave
        rot["body"] = (pitch, 4*breathe + gust*(23*ready-21*strike), roll+bank)
        rot["mask"] = (lean*.55 - 5*breathe, 0, -roll*.52)
        rot["rudder"] = (7*breathe + 13*strike, -18*breathe+16*strike, 8*breathe)
        rot["streamer"] = (-11*loop*cos(beat), -24*loop*cos(beat)-21*recoil, roll*.54)
        for s, end in [(-1, "_L"), (1, "_R")]:
            flap = 12*idle+20*walk
            spread = 20*ready - 23*strike + 13*open_up + 8*recoil
            spread += rain*(-29*ready+36*strike) + 12*heave + gust*s*13*strike
            rot["wing"+end] = (-8*ready, 7*s*strike, s*(flap*sin(beat)+spread))
            rot["sail"+end] = (6*breathe, 4*s*breathe, s*(.68*flap*sin(beat-.93)+.45*spread))
            rot["tip"+end] = (4*breathe, 7*s*breathe, s*(.69*flap*sin(beat-1.6)+.52*spread))
            rot["cargo"+end] = (-10*breathe+19*strike-15*recoil+rain*(33*ready-56*strike), 0,
                                -roll-s*(.91*spread+.95*flap*sin(beat-.38)) + 6*loop*cos(beat))
        lift = bob*1.7 + .17*ready - .14*strike + .12*roar
        return rot, (walk*.07*sin(beat), lift + .15*heave + .24*rain*ready, .11*strike)


if __name__ == "__main__":
    for guardian in ATTACKS:
        Guardian(guardian).save()
