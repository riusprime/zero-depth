"""Bake Keeper rigs from the five original single-primitive GLBs with NumPy and Pillow."""
import argparse
import importlib
import json
from pathlib import Path
import struct
import numpy as np
from kinematics import Rig, ry

MODELS = {
    # source filename, pivot in source centimetres, heading adjustment
    'iron_duelist': ('iron duelist', (10.6, 0, -3.4), 0),
    'standard_bearer': ('Standart Bearer', (-8, 0, 0), 0),
    'rampart': ('Rampart', (0, 0, -3), 0),
    'harpooner': ('harpooner', (0, 0, -4), 24),
    'mender': ('mender', (0, 0, 0), 0),
}


def quats(rot):
    # Extract the dominant component first to handle swings through 180 degrees.
    result = []
    for m in rot:

        v = m[2, 1]-m[1, 2], m[0, 2]-m[2, 0], m[1, 0]-m[0, 1]
        q = np.block([[m + m.T - np.eye(3) * np.trace(m), np.array(v)[:, None]],
                      [np.array(v)[None, :], np.trace(m)]]) + np.eye(4)
        q = q[np.argmax(np.diag(q))]
        q /= np.linalg.norm(q)
        if result and result[-1] @ q < 0:
            q = -q
        result.append(q)
    return np.array(result)


class Asset:
    def __init__(self, path, name):
        filename, origin, yaw = MODELS[name]
        data = (Path(path) / (filename + '.glb')).read_bytes()
        n = struct.unpack_from('<I', data, 12)[0]
        self.doc = j = json.loads(data[20:20+n])
        assert len(j['meshes']) == len(j['nodes']) == 1 and 'skins' not in j
        self.buf = bytearray(data[n+28:])
        self.prim = p = j['meshes'][0]['primitives'][0]
        attr = p['attributes']
        assert set(attr) == {'POSITION', 'NORMAL', 'TEXCOORD_0'}
        pos = self.read(attr['POSITION'])
        self.scale = 1 / (100 * float(pos[:, 1].max()))
        self.xyz = pos.astype(float) @ ry(yaw).T * 100 - origin
        self.normals = self.read(attr['NORMAL']).astype(float) @ ry(yaw).T
        self.faces = self.read(p['indices']).reshape(-1, 3).copy()
        self.rig = Rig(self.xyz, self.faces)
        if name == 'standard_bearer':
            # Teal fabric meets dark bronze on a continuous, welded surface.
            import io
            from PIL import Image
            view = j['bufferViews'][j['images'][0]['bufferView']]
            start = view.get('byteOffset', 0)
            image = Image.open(io.BytesIO(self.buf[start:start+view['byteLength']])).convert('RGB')
            uv = self.read(attr['TEXCOORD_0'])
            u, v = np.rint(uv * (np.array(image.size)-1)).astype(int).T
            self.rig.color = np.array(image, dtype=float)[v, u]

    def read(self, index):
        a = self.doc['accessors'][index]
        offset = self.doc['bufferViews'][a['bufferView']]['byteOffset'] + a.get('byteOffset', 0)
        size = {'VEC3': 3, 'VEC2': 2, 'SCALAR': 1}[a['type']]
        dtype = {5126: '<f4', 5125: '<u4', 5123: '<u2'}[a['componentType']]
        return np.frombuffer(self.buf, dtype, a['count'] * size, offset).reshape(-1, size)

    def add(self, data, kind, vertex=False, byte=False):
        data = np.asarray(data, dtype='u1' if byte else '<f4')
        j = self.doc
        self.buf.extend(bytes(-len(self.buf) % 4))
        v = dict(buffer=0, byteLength=data.nbytes, byteOffset=len(self.buf))
        if vertex:
            v['target'] = 34962
        a = dict(bufferView=len(j['bufferViews']), type=kind, count=len(data),
                 componentType=5121 if byte else 5126)
        if kind == 'SCALAR':
            a.update(min=[float(data.min())], max=[float(data.max())])
        j['bufferViews'].append(v)
        j['accessors'].append(a)
        self.buf.extend(data.tobytes())
        return len(j['accessors']) - 1

    def write(self, dest, name):
        rig, j, s = self.rig, self.doc, self.scale
        attr = self.prim['attributes']
        self.read(attr['POSITION'])[:] = self.xyz * s
        self.read(attr['NORMAL'])[:] = self.normals
        j['accessors'][attr['POSITION']].update(min=(self.xyz*s).min(0).tolist(),
                                                max=(self.xyz*s).max(0).tolist())
        attr['JOINTS_0'] = self.add(rig.joints, 'VEC4', True, True)
        attr['WEIGHTS_0'] = self.add(rig.weights, 'VEC4', True)
        j['nodes'][0].update(name=name + '_mesh', skin=0)
        j['meshes'][0]['name'] = name
        j['scenes'][0].update(name=name, nodes=[0, 1])
        ids = {k: i+1 for i, k in enumerate(rig.rest)}
        inverse = []
        for k, point in rig.rest.items():
            parent = rig.parent[k]
            if parent:
                j['nodes'][ids[parent]].setdefault('children', []).append(ids[k])
            j['nodes'].append(dict(name=k, translation=((point - rig.rest.get(parent, 0))*s).tolist()))
            m = np.eye(4)
            m[3, :3] = -point*s  # glTF stores matrices in column-major order
            inverse.append(m)
        j['skins'] = [dict(name=name + '_rig', skeleton=1, joints=list(ids.values()),
                           inverseBindMatrices=self.add(inverse, 'MAT4'))]
        j['animations'] = []
        for clip, poses in rig.clips.items():
            samplers, channels = [], []
            times = self.add(np.arange(len(poses))/60, 'SCALAR')

            def track(k, path, data, kind):
                target = dict(node=ids[k], path=path)
                channels.append(dict(sampler=len(samplers), target=target))
                samplers.append(dict(input=times, output=self.add(data, kind), interpolation='LINEAR'))

            root = next(iter(ids))
            track(root, 'translation', [p.p[root]*s for p in poses], 'VEC3')
            if 'Crystal' in ids:
                track('Crystal', 'translation',
                      [p.r[root].T @ (p.p['Crystal'] - p.p[root])*s for p in poses], 'VEC3')
            for k in ids:
                rot = np.array([p.local[k] for p in poses])
                if abs(rot - np.eye(3)).max() > 1e-6:
                    track(k, 'rotation', quats(rot), 'VEC4')
            j['animations'].append(dict(name=clip, samplers=samplers, channels=channels))
        j['buffers'][0]['byteLength'] = len(self.buf)
        j['asset']['generator'] = 'Zero Depth Keeper FK bake'
        header = json.dumps(j, separators=(',', ':'), allow_nan=False).encode()
        header += b' ' * (-len(header) % 4)
        dest.mkdir(exist_ok=True, parents=True)
        with (dest / (name + '.glb')).open('wb') as f:
            f.write(struct.pack('<4sIII4s', b'glTF', 2, 28+len(header)+len(self.buf),
                                len(header), b'JSON'))
            f.write(header)
            f.write(struct.pack('<I4s', len(self.buf), b'BIN\0'))
            f.write(self.buf)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('--dest', type=Path, default=Path('assets/models/keeper'))
    parser.add_argument('--model', choices=MODELS)
    args = parser.parse_args()
    for model in [args.model] if args.model else MODELS:
        asset = Asset(args.source, model)
        importlib.import_module(model).build(asset.rig)
        asset.write(args.dest, model)
        print(model, len(asset.rig.rest), 'bones', list(asset.rig.clips))
