"""Bake normalized game meshes in background Blender after bake_stage_meshes.gd extract.

All work is local to build/stage-meshes. The renderer reuses the loaded material.
Each loop carries its original UV and authored normal across the edge collapses.
No material, image, layout transform or collision shape is exported by this tool.
"""
from pathlib import Path
import json
import math
import struct
import sys

import bpy
from mathutils import Vector

WORK = Path(__file__).resolve().parents[2] / "build" / "stage-meshes"
V3 = struct.Struct("<3f")
V2 = struct.Struct("<2f")


def read_mesh(name):
    data = (WORK / (name + ".full")).read_bytes()
    n, m = struct.unpack_from("<II", data)
    assert n > 0 and m % 3 == 0 and len(data) == 8 + n * 32 + m * 4
    vertices = list(V3.iter_unpack(data[8:8 + n * 12]))
    normals = list(V3.iter_unpack(data[8 + n * 12:8 + n * 24]))
    uv = list(V2.iter_unpack(data[8 + n * 24:8 + n * 32]))
    indices = struct.unpack_from("<%dI" % m, data, 8 + n * 32)
    assert max(indices) < n and all(math.isfinite(x) for v in vertices for x in v)
    return vertices, normals, uv, indices


def bounds(vertices):
    return [(min(a), max(a)) for a in zip(*vertices)]


def write_mesh(name, positions, shading, uv, faces):
    n = len(positions)
    assert n == len(shading) == len(uv)
    with (WORK / (name + ".reduced")).open("wb") as file:
        file.write(struct.pack("<II", n, len(faces)))
        for block, fmt in ((positions, V3), (shading, V3), (uv, V2)):
            for v in block:
                assert all(math.isfinite(a) for a in v)
                file.write(fmt.pack(*v))
        file.write(struct.pack("<%dI" % len(faces), *faces))


def bake(name, goal):
    positions, normals, uv, indices = read_mesh(name)
    # Normalize only the topological connectivity. The UV and normal on
    # either side of every texture/hard edge stay per-corner attributes.
    weld = {}
    points = []
    remap = []
    for p in positions:
        key = tuple(round(v, 5) for v in p)
        if key not in weld:
            weld[key] = len(points)
            points.append(p)
        remap.append(weld[key])
    corners, faces = [], []
    for i in range(0, len(indices), 3):
        face = tuple(remap[v] for v in indices[i:i + 3])
        if len(set(face)) == 3:
            corners.extend(indices[i:i + 3])
            faces.append(face)
    assert len(faces) > goal > 50
    mesh = bpy.data.meshes.new("Source_" + name)
    mesh.from_pydata(points, [], faces)
    mesh.update()
    assert len(mesh.loops) == len(corners)
    tex = mesh.uv_layers.new(name="KitUV")
    tex.uv.foreach_set("vector", [x for i in corners for x in uv[i]])
    shading = mesh.attributes.new("kit_normal", "FLOAT_VECTOR", "CORNER")
    shading.data.foreach_set("vector", [x for i in corners for x in normals[i]])
    obj = bpy.data.objects.new("Scenery_" + name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    shrink = obj.modifiers.new("Scenery", type="DECIMATE")
    shrink.decimate_type = "COLLAPSE"
    shrink.ratio = min(1.0, goal / len(faces))
    shrink.use_collapse_triangulate = True
    graph = bpy.context.evaluated_depsgraph_get()
    graph.update()
    evaluated = obj.evaluated_get(graph)
    result = evaluated.to_mesh(preserve_all_data_layers=True, depsgraph=graph)
    result.calc_loop_triangles()
    split = result.attributes["kit_normal"].data
    tex_uv = result.uv_layers["KitUV"].uv
    before, after = bounds(positions), bounds([tuple(v.co) for v in result.vertices])
    extent = [(b-a)/(d-c) for (a, b), (c, d) in zip(before, after)]
    assert all(0.7 < x < 1.4 for x in extent), (name, extent)
    # Return the original bounds to keep the feet, height and width exact.
    fixed = [tuple(before[k][0] + (v.co[k]-after[k][0])*extent[k] for k in range(3))
             for v in result.vertices]
    verts, shade, coords, triangles, seen = [], [], [], [], {}
    for tri in result.loop_triangles:
        for i in tri.loops:
            j = result.loops[i].vertex_index
            normal = Vector(tuple(split[i].vector[k] / extent[k] for k in range(3)))
            if normal.length_squared < 1e-8:
                # The input triangles are clockwise on their visible side.
                normal = -tri.normal
            if normal.length_squared < 1e-8:
                normal = Vector((0, 1, 0))
            normal.normalize()
            texel = tuple(tex_uv[i].vector)
            key = (j, texel, tuple(normal))
            if key not in seen:
                seen[key] = len(verts)
                verts.append(fixed[j])
                shade.append(tuple(normal))
                coords.append(texel)
            triangles.append(seen[key])
    assert 150 < len(triangles) < len(indices)
    assert max(u for u, v in coords) - min(u for u, v in coords) > 0.001, name
    write_mesh(name, verts, shade, coords, triangles)
    evaluated.to_mesh_clear()
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.meshes.remove(mesh)
    return dict(name=name, original=len(indices)//3, goal=goal, triangles=len(triangles)//3,
                vertices=len(verts), original_vertices=len(positions), normalization=extent)


def main():
    plan = json.loads((WORK / "plan.json").read_text(encoding="utf-8-sig"))
    scale = float(sys.argv[sys.argv.index("--")+1]) if "--" in sys.argv else 1.0
    assert 0.42 <= scale <= 1.5
    output = []
    for name in sorted(plan):
        assert name.replace("_", "").isalnum()
        item = bake(name, round(plan[name] * scale))
        print("DETAIL", name, item["original"], item["triangles"], flush=True)
        output.append(item)
    (WORK / "detail.json").write_text(json.dumps(output, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
