"""Prepare the four approved P1 meshes as rigid parts for Zero Depth.

Pass a folder containing the original, unmodified GLBs in their Tripo job directories.
Only the derived cuts are part of the game. The editor import stage is import_fold.gd.
Uses NumPy and Pillow to read the embedded material for vertex colors.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path
import struct
import numpy as np
from PIL import Image

JOBS = {
    'fusion_altar': 'fusion-shrine-b-0e81fcd2',
    'void_stalker': 'void-stalker-2a0b9f2c',
    'void_knight': 'void-knight-89aa55b7',
    'void_sentry': 'void-sentry-cf81a592',
}


def glb(path):
    data = path.read_bytes()
    sig, version, size, length, kind = struct.unpack_from('<4sIII4s', data)
    assert sig == b'glTF' and version == 2 and kind == b'JSON' and size == len(data)
    scene = json.loads(data[20:20+length])
    raw = memoryview(data)[28+length:]

    def view(slot):
        record = scene['bufferViews'][slot]
        assert 'byteStride' not in record
        start = record.get('byteOffset', 0)
        return raw[start:start+record['byteLength']]

    def array(slot, width):
        a = scene['accessors'][slot]
        values = np.frombuffer(view(a['bufferView']), {5123:'<u2', 5125:'<u4', 5126:'<f4'}[a['componentType']],
                               count=a['count']*width, offset=a.get('byteOffset',0))
        return values.reshape(-1, width)

    assert len(scene['meshes']) == len(scene['nodes']) == 1
    assert set(scene['nodes'][0]) <= {'mesh', 'name'}
    mesh, = scene['meshes'][0]['primitives']
    assert mesh.get('mode',4) == 4
    m = mesh['attributes']
    v = array(m['POSITION'],3).astype(float)
    uv = array(m['TEXCOORD_0'],2).astype(float)
    normal = array(m['NORMAL'],3).astype(float)
    faces = array(mesh['indices'],1).astype(int).reshape(-1,3)
    assert 0 <= faces.min() and faces.max() < len(v)
    pbr = scene['materials'][mesh['material']]['pbrMetallicRoughness']
    tex = scene['textures'][pbr['baseColorTexture']['index']]
    source = scene['images'][tex['source']]
    # Read only. No texture atlas, UV rewrite or runtime color-map dependency.
    color = np.asarray(Image.open(io.BytesIO(view(source['bufferView']))))[:, :, :3]
    assert color.ndim == 3
    quads = uv[faces]
    # Sample inside each UV island so seam padding does not tint the model.
    def rgb(coords):
        x, y = np.clip(np.round(coords * (color.shape[1]-1, color.shape[0]-1)), 0,
                       (color.shape[1]-1, color.shape[0]-1)).astype(int).T
        return color[y, x].astype(float)/255.
    center = quads.mean(axis=1)
    samples = np.stack([rgb((uv[faces[:,k]]*0.68 + center*0.32)) for k in range(3)],axis=1)
    dyes = .28*rgb(center) + .72*np.median(samples,axis=1)
    points = np.concatenate((v[faces], normal[faces]), axis=2)
    assert np.isfinite(points).all() and np.isfinite(dyes).all()
    return points, dyes, hashlib.sha256(data).hexdigest()


def components(points):
    """Use coincident world positions, not vertex indices split by UV islands."""
    vertices, ix = np.unique(points[:,:,:3].reshape(-1,3), axis=0, return_inverse=True)
    links = list(range(len(vertices)))
    def root(k):
        while k != links[k]:
            links[k] = links[links[k]]
            k = links[k]
        return k
    for i,j,k in ix.reshape(-1,3):
        links[root(j)] = root(i)
        links[root(k)] = root(i)
    islands = {}
    for i,k in enumerate(ix.reshape(-1,3)[:,0]):
        islands.setdefault(root(k),[]).append(i)
    return sorted(islands.values(),key=len,reverse=True)


def inspect(name, points, dyes):
    groups = components(points)
    print(name, len(points), 'triangles,', len(groups), 'islands')
    for idx, part in enumerate(groups):
        q = dyes[part]*255
        print('  ',idx, len(part), 'base', (np.percentile(q,[15,50,85],axis=0)).astype(int).tolist())
    print('  Limits', np.percentile(dyes*255,[1,5,50,95,99],axis=0).astype(int).tolist())

# The cuts and pivots below belong to these particular meshes. Reject a
# substituted job even if it happens to contain the same number of islands.
SOURCE_SHA = {
    'fusion_altar':'b00104c7e205f56f5fae666a5cc176d172a7518bb74e147f5d9f58e189d4413c',
    'void_stalker':'e1a90341a7c897d2c2ae1eb781f9b85ce13841cad1dd49e6e94f9c7f334b21ac',
    'void_knight':'b195a8a7b692b5507b88391f79b8fc1f237a73d421b5e4126cf2b12c820a6c02',
    'void_sentry':'13f6c698e9848c3883d905d2f7c2894f1ea468bc1d0c09743bce94106fb00992',
}
WHITE = (1.,1.,1.)
CAP = (0.18,0.12,0.23)
ZERO = np.zeros(3)


def unit(data):
    return data / np.maximum(np.linalg.norm(data,axis=-1,keepdims=True),1e-10)


def key(p):
    return tuple(p[:3].round(6))


def cut(pieces, plane):
    """Split each crossed triangle at the hinge. Keep both windings."""
    buckets = [[], []]
    for tri,dye in pieces:
        dist = [float(plane(*v[:3])) for v in tri]
        if max(dist)<=0.:
            buckets[0].append((tri,dye))
            continue
        if min(dist)>=0.:
            buckets[1].append((tri,dye))
            continue
        verts = [[], []]
        for k, point in enumerate(tri):
            a,b = dist[k-1],dist[k]
            if a*b<0:
                t = a/(a-b)
                mid = tri[k-1]*(1.-t)+point*t
                mid[3:] = unit(mid[3:])
                for arr in verts:
                    arr.append(mid)
            if b<=0:
                verts[0].append(point)
            if b>=0:
                verts[1].append(point)
        for group,arr in zip(buckets,verts):
            for i in range(2,len(arr)):
                group.append((np.array([arr[0],arr[i-1],arr[i]]),dye))
    assert buckets[0] and buckets[1]
    return buckets


def seal(pieces):
    """Close each exposed boundary separately. Never bridge two moving parts."""
    edges = {}
    for tri,_ in pieces:
        for i in range(3):
            u,v = tri[i-1,:3],tri[i,:3]
            a,b = key(u),key(v)
            if a==b:
                continue
            if (b,a) in edges:
                del edges[b,a]
            else:
                edges[a,b]=(u,v)
    loops = []
    while edges:
        (first,at),(base,_) = edges.popitem()
        chain = [base]
        while at!=first:
            nxt = next((k for k in edges if k[0]==at),None)
            if nxt is None:
                raise ValueError(f'Open cut starting at {first} missing {at}')
            chain.append(edges.pop(nxt)[0])
            at = nxt[1]
        if len(chain)>=3:
            loops.append(chain)
    for chain in loops:
        middle = np.mean(chain,axis=0)
        if len(chain)==3:
            middle = chain[2]
            chain = chain[:2]
        for k in (range(len(chain)) if len(chain)>2 else [1]):
            a,b = chain[k],chain[k-1]
            normal = unit(np.cross(b-a,middle-a))
            if np.dot(normal,normal)>.9:
                tri = np.column_stack((np.array([a,b,middle]),np.tile(normal,(3,1))))
                pieces.append((tri,CAP))


def surface(pieces, pivot, matrix, offset, material, remap):
    if not pieces:
        return None
    data = np.array([t for t,c in pieces])
    p = data[:,:,:3] @ matrix.T + offset
    n = unit(data[:,:,3:] @ np.linalg.inv(matrix))
    if remap is not None:
        p = remap(p)
    p -= pivot
    # Keep authored normals. A local palette recovers black stone detail under
    # the campaign lighting. Sample colours within the same material band on
    # coincident vertices, keeping metal borders and light inlays sharp.
    dye = np.array([c for t,c in pieces])
    colors, bands = palette(dye, material)
    keys = np.concatenate((p.round(6),n.round(4),np.repeat(bands[:,None,None],3,1)),axis=2)
    _, keep, ix = np.unique(keys.reshape(-1,7),axis=0,return_index=True,return_inverse=True)
    ix = ix.reshape(-1)
    color = np.stack([np.bincount(ix,c.repeat(3))/np.bincount(ix) for c in colors.T],axis=1)
    points = p.reshape(-1,3)[keep]
    normals = n.reshape(-1,3)[keep]
    hits = ix.reshape(-1,3)
    if np.linalg.det(matrix)>0:
        hits = hits[:,[0,2,1]]
    assert np.isfinite(points).all() and np.isfinite(color).all() and np.isfinite(normals).all()
    return dict(pos=points,normal=normals,dye=np.clip(color,0,1),faces=hits)


def palette(dye,material):
    r,g,b = dye.T
    zero = np.zeros(len(r),int)
    if material=='fire':
        return np.full_like(dye,WHITE), zero
    if material=='moon':
        return np.maximum(dye, (.35,.52,.76)), zero
    if material=='slate':
        brass = (r > b*1.24) & (r > g*1.11)
        lamp = (b > r*1.08) & (b>.4)
        light = (.4*r+.4*g+.2*b)
        stone = np.stack((light*.83+.066,light*.77+.060,light*.88+.106),axis=1)
        metal = np.stack((.32+r*.81,.18+g*.86,.062+b*.75),axis=1)
        return np.where(lamp[:,None],dye,np.where(brass[:,None],metal,stone)),brass.astype(int)+2*lamp
    if material=='mask':
        return np.maximum(dye,(.68,.59,.78)),zero
    gain = .88 if material=='shell' else 1.12
    value = np.clip(dye*gain+(.06,.046,.09),.0,.90)
    return value,np.where((b>.47)&(r>.29),1,0)


class Parts:
    def __init__(self,src,dye):
        self.parts = {}
        self.groups = [[(src[i],dye[i]) for i in group] for group in components(src)]

    def put(self,name,at,pieces,scale,shift,material='violet',glow=False,remap=None):
        slot = self.parts.setdefault(name,dict(pivot=np.array(at,dtype=float),layers=[None,None]))
        assert np.allclose(at,slot['pivot']) and slot['layers'][int(glow)] is None
        matrix = np.asarray(scale) if np.ndim(scale)==2 else np.eye(3)*scale
        if material!='shell' and (not glow or material=='fire'):
            seal(pieces)
        slot['layers'][int(glow)] = surface(pieces,slot['pivot'],matrix,shift,material,remap)

    def write(self,base,sha):
        blob = bytearray()
        table = []
        for label,rec in self.parts.items():
            row = dict(name=label,pivot=rec['pivot'].round(6).tolist(),layers=[])
            for layer in rec['layers']:
                if layer is None:
                    row['layers'].append(None)
                    continue
                count = len(layer['pos'])
                faces = len(layer['faces'])
                row['layers'].append(dict(vertices=count,faces=faces))
                for kind in ['pos','normal','dye','faces']:
                    blob += layer[kind].astype('<i4' if kind=='faces' else '<f4').tobytes()
            table.append(row)
        meta = dict(source=sha,parts=table,size=len(blob),sha256=hashlib.sha256(blob).hexdigest())
        base.with_suffix('.meta.json').write_text(json.dumps(meta,indent=2)+'\n',encoding='utf-8')
        base.with_suffix('.rig').write_bytes(blob)
        verts,faces = (sum(l[k] for r in table for l in r['layers'] if l) for k in ['vertices','faces'])
        print(base.stem,len(table),'pivots',verts,'vertices',faces,'triangles')

def shrine(model):
    # The source faces +X. Match the other shrine front faces (+Z), preserve
    # the depth of the steps, and keep the two tablet launchers independent.
    groups = model.groups
    assert len(groups)==20
    axes = np.array([[0,0,-1.355],[0,1.32,0],[1.34,0,0]])
    base = np.array([0,.4990234375*1.32,.055])
    stone = [p for i,g in enumerate(groups) if i not in (0,1,8) for p in g]
    for slot,label,side in [(0,'arm_l',-1),(1,'arm_r',1)]:
        foot,arm = cut(groups[slot],lambda x,y,z:y+.126)
        stone.extend(foot)
        model.put(label,(side*.425,.508,-.207),arm,axes,base,'slate')
    model.put('base',ZERO,stone,axes,base,'slate')
    # Rotate about the gem itself. Its rise and drop are separate tracks.
    center = np.array([-.2295,.2959,-.0024])
    model.put('prism',ZERO,groups[8],axes,-axes@center,'moon')


def sentry(model):
    top,base,gem = model.groups
    at = np.array([0,.44,0])
    model.put('core',at,gem,.99,at,'fire',True)
    for slot,label,side in [(top,'top',1),(base,'base',-1)]:
        pivot = np.array([0,.44+side*.104,0])
        shift = at + np.array([0,.025*side,0])
        # Preserve the inset on each half. The bright lip follows the moving
        # part and receives the same windup multiplier as the central lens.
        lip = [piece for piece in slot if np.max(piece[0][:,1]*side)<.116 and piece[1][0]>.40]
        other = [piece for piece in slot if not (np.max(piece[0][:,1]*side)<.116 and piece[1][0]>.40)]
        assert lip and other
        model.put(label,pivot,other,.87,shift,'shell')
        model.put(label,pivot,lip,.87,shift,'shell',True)


def stalker(model):
    main,mask = model.groups
    shift = np.array([0,.507,0])
    # Give each paired leg a rigid upper and lower section. Move the tips
    # to the same contact plane used by FoldMotion's two-link solve. The
    # correction vanishes smoothly by the knee, preserving the original hips.
    for side,tag in [(-1,'l'),(1,'r')]:
        for reach,name in [(1,'front_'),(-1,'rear_')]:
            main,leg = cut(main,lambda x,y,z:min(-.060-y,z*side-.191,x*reach-.065))
            lower,upper = cut(leg,lambda x,y,z:y+.175)
            tag_full = name+tag
            hip = np.array([.176*reach,.475,.149*side])
            knee = np.array([.275*reach,.352,.317*side])
            lowest = min((v[:3] for tri,c in lower for v in tri),key=lambda p:p[1])
            toe = np.array([reach*.455,0,side*.389])
            offset = toe-(lowest+shift)
            def sole(p):
                t = np.clip((.332-p[:,:,1])/(.332-lowest[1]-shift[1]),0.,1.)
                return p + t[:,:,None] * offset
            model.put('leg_'+tag_full,hip,upper,1.,shift)
            model.put('shin_'+tag_full,knee,lower,1.,shift,remap=sole)
    for side,tag in [(-1,'l'),(1,'r')]:
        main,fin = cut(main,lambda x,y,z:min(y+.038,z*side-.182-.1*y))
        model.put('pauldron_'+tag,(.054,.552,.18*side),fin,1.,shift)
    # The pale mask is a separate, swivelling, faceted plate.
    model.put('mask',(.312,.655,0),mask,1.,shift,'mask')
    model.put('body',(0,.47,0),main,1.,shift)


def knight(model):
    body,leg_r,leg_l,arm_l,arm_r,heart,cube_r,cube_l,mask = model.groups
    shift = np.array([-.064,.814,-.017])
    scale = 1.68
    for side,tag,leg,limb,cube in [(-1,'l',leg_l,arm_l,cube_l),(1,'r',leg_r,arm_r,cube_r)]:
        shin,thigh = cut(leg,lambda x,y,z:y+.173)
        model.put('leg_'+tag,(.099,.803,.123*side),thigh,scale,shift)
        model.put('shin_'+tag,(.125,.523,.227*side),shin,scale,shift)
        model.put('arm_'+tag,(.03,1.047,.298*side),limb,scale,shift)
        pts = np.concatenate([t[:,:3] for t,c in cube])
        origin = (pts.max(axis=0)+pts.min(axis=0))*.5
        model.put('fist_'+tag,origin*scale+shift,cube,scale,shift)
        body,plate = cut(body,lambda x,y,z:min(y-.087,side*(z-.013)-.165))
        model.put('pauldron_'+tag,(-.036,1.06,.269*side),plate,scale,shift)
    model.put('mask',(.348,1.204,0),mask,scale,shift,'mask')
    model.put('body',(0,.963,0),body,scale,shift)
    model.put('body',(0,.963,0),heart,scale,shift,'fire',True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources',type=Path)
    parser.add_argument('out',type=Path)
    parser.add_argument('--inspect',action='store_true')
    args = parser.parse_args()
    args.out.mkdir(exist_ok=True,parents=True)
    for name,folder in JOBS.items():
        mesh,colors,sha = glb(args.sources/folder/'model.glb')
        assert sha == SOURCE_SHA[name]
        if args.inspect:
            inspect(name,mesh,colors)
            continue
        model = Parts(mesh,colors)
        {'fusion_altar':shrine,'void_stalker':stalker,'void_knight':knight,
         'void_sentry':sentry}[name](model)
        model.write(args.out/name,sha)


if __name__ == '__main__':
    main()
