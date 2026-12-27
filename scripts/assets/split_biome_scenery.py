"""Separate grouped Tripo props on verified empty vertical planes.

Run from the root. The default writes only the inspection views in build/.
Set GODOT to the project engine for the mesh simplifier when installing.
    python scripts/assets/split_biome_scenery.py forest_masonry
    python scripts/assets/split_biome_scenery.py forest_masonry --install
    python scripts/assets/split_biome_scenery.py bell_court --turn bronze_winch=15

Input is one indexed Tripo primitive in a horizontal line, with a colour
atlas. Output is a grounded kit piece of unit height with its front on +Z.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path
import struct
import numpy as np
from PIL import Image, ImageDraw

import hatchling_swarmer_prep as shared

mi = shared.mi_prep

SOURCE = Path("art_raw/region_studio/tripo-out")
KIT = Path("assets/models/kit")
SHEETS = {
    "founders": ("oath_sentinel", "silk_trader", "sun_bell"),
    "forest_masonry": ("root_buttress", "ivy_pier", "saffron_stump", "fallen_arch"),
    "bell_court": ("lancet_pier", "bronze_winch", "belfry_yoke", "clapper_cradle"),
    "market_arcade": ("rug_booth", "flower_pier", "spice_baskets", "mosaic_font"),
    "forest_canopy": ("canopy_arch", "seed_lantern", "moon_bloom", "split_oak"),
    "bell_works": ("sundial", "broken_cogs", "bell_weight", "fallen_bell"),
    "market_port": ("mooring_crane", "carpet_rack", "rope_bollard", "fruit_dome"),
}
TURNS = {}
LARGE = {"belfry_yoke", "canopy_arch", "rug_booth", "mooring_crane", "split_oak"}


def read(path):
    with open(path, "rb") as f:
        header = f.read(20)
        doc = json.loads(f.read(struct.unpack_from("<I", header, 12)[0]))
    assert len(doc["meshes"]) == 1 and len(doc["meshes"][0]["primitives"]) == 1
    for node in doc["nodes"]:
        assert not any(key in node for key in ("matrix", "rotation", "scale")) and not any(node.get("translation", []))
    for attr in doc["accessors"]:
        view = doc["bufferViews"][attr["bufferView"]]
        if "byteStride" in view:
            components = {"VEC3": 3, "VEC2": 2, "VEC4": 4, "SCALAR": 1}[attr["type"]]
            assert view["byteStride"] == components * (2 if attr["componentType"] == 5123 else 4)
    p, uv, faces, rgb = mi.read_glb(path)
    assert np.isfinite(p).all() and np.isfinite(uv).all()
    return p, uv, faces, rgb


def split(x, faces, count=4):
    # A vertex gap alone can cross a triangle. Instead merge the projections
    # of whole triangles. Rank only planes with no surface on either side.
    bounds = x[faces]
    lo, hi = bounds.min(axis=1), bounds.max(axis=1)
    ids = lo.argsort()
    starts = lo[ids][1:]
    ends = np.maximum.accumulate(hi[ids])[:-1]
    widths = starts - ends
    gaps = np.flatnonzero(widths > np.ptp(x) * 0.00015)
    gaps = gaps[np.argsort(-widths[gaps])]
    print("Gaps (centre %, width %):", [(round(float(100*(starts[i]+ends[i]-2*x.min())/(2*np.ptp(x))),2),
        round(float(100*widths[i]/np.ptp(x)),2)) for i in gaps[:9]])
    if len(gaps) < count - 1:
        raise ValueError("Not enough empty planes. Inspect the combined render before using the sheet.")
    cuts = np.sort((starts[gaps[:count - 1]] + ends[gaps[:count - 1]]) * .5)
    groups = np.searchsorted(cuts, bounds)
    if np.any(np.ptp(groups, axis=1)):
        raise ValueError("Geometry crosses the split")
    parts = [faces[groups[:, 0] == k] for k in range(count)]
    if min(map(len, parts)) < 140:
        raise ValueError("A part is too small for a full object")
    return parts


def draw(proof, p, f, c, box, label, yaw=0, pitch=0):
    """Orthographic front and elevated three-quarter views from actual faces."""
    x0, y0, w, h = box
    r, a = np.radians([yaw, pitch])
    u = p @ np.array([np.cos(r), 0, -np.sin(r)])
    v = p @ np.array([-np.sin(r)*np.sin(a), np.cos(a), -np.cos(r)*np.sin(a)])
    d = p @ np.array([np.sin(r)*np.cos(a), np.sin(a), np.cos(r)*np.cos(a)])
    s = min((w-18)/np.ptp(u), (h-35)/np.ptp(v))
    pts = np.stack((x0+w/2+s*(u-.5*(u.max()+u.min())), y0+(h-18)/2-s*(v-.5*(v.max()+v.min()))), axis=1)
    n, _ = mi.face_normals(p, f)
    light = np.clip(.77+n @ np.array([-.29,.46,.24]), .46, 1.16)
    tint = np.clip((c * light[:, None])*255, 0, 255).astype(int)
    for i in d[f].mean(axis=1).argsort():
        proof.polygon(pts[f[i]].ravel().tolist(), tuple(tint[i]))
    if label:
        proof.text((x0+9,y0+h-22), label, fill="#ffffff")


def save(name, p, uv, f, rgb):
    # Rejoin hard UV seams only when computing the normal fan.
    _, first, links = np.unique(p.round(6), axis=0, return_index=True, return_inverse=True)
    normals = mi.corner_normals(p[first], links.ravel()[f]).reshape(-1, 3)
    stream = np.column_stack((p[f].reshape(-1,3), normals, uv[f].reshape(-1,2)))
    vals, inv = np.unique(stream.astype("f"), axis=0, return_inverse=True)
    surface = (0, vals[:, :3], vals[:, 3:6], vals[:, 6:], inv.reshape(-1, 3))
    tex = Image.fromarray(np.clip(rgb * 255, 0, 255).round().astype(np.uint8))
    limit = 1536 if name in LARGE else 1024
    tex.thumbnail((limit, limit), Image.Resampling.LANCZOS)
    buf = io.BytesIO()
    tex.save(buf, "JPEG", quality=94, optimize=True)
    path = KIT / (name + ".glb")
    mi.write_glb(path, name, [("Body", np.zeros(3), [surface])], buf.getvalue(), [mi.material("base")])
    v, _, tris, _ = mi.read_glb(path)
    assert len(tris) == len(f) and abs(v[:,1].min()) < .0001 and abs(v[:,1].max()-1.0) < .0001
    return {"id":name, "path":path.as_posix(), "sha256":hashlib.sha256(path.read_bytes()).hexdigest()}


def prep(sheet, args):
    folder = sheet.replace("_", "-")
    files = sorted(SOURCE.rglob(f"{folder}-*/model.glb"), key=lambda f: f.stat().st_mtime)
    if not files and not args.input:
        raise ValueError(f"No {folder}-*/model.glb under {SOURCE}")
    path = args.input or files[-1]
    original, uv, faces, rgb = read(path)
    yaw = args.yaw if args.yaw is not None else (-90 if np.ptp(original[:,2]) > np.ptp(original[:,0]) else 0)
    p, _ = mi.to_game_frame(original, 1, yaw)
    print(path, "yaw", yaw, "triangles", len(faces), "atlas", rgb.shape)
    h, w, _ = rgb.shape

    def colours(tri):
        loc = np.clip(uv[tri].mean(axis=1),0,1) * np.array([w-1,h-1])
        return rgb[loc[:,1].round().astype(int), loc[:,0].round().astype(int)]

    proof = Image.new("RGB", (1320, 750), "#22212d")
    d = ImageDraw.Draw(proof)
    Path("build").mkdir(exist_ok=True)
    pic = Path("build") / f"kit-{sheet}.png"
    draw(d, p, faces, colours(faces), (0, 0, 1320, 750), "input")
    proof.save(pic)
    # The projecting awning clears the bell post on an inclined plane.
    projection = p[:,0] - .12*p[:,1] if sheet == "founders" else p[:,0]
    groups = split(projection, faces, len(SHEETS[sheet]))
    turns = TURNS.copy()
    for entry in args.turn:
        key, val = entry.split("=")
        turns[key] = float(val)
    rows = []
    d.rectangle((0,0,1320,750),fill="#22212d")
    for j,(name,faces) in enumerate(zip(SHEETS[sheet],groups)):
        budget = 6000 if name in LARGE else 4200
        if args.install and len(faces)>budget:
            faces = mi.simplify(p,faces,budget,lock_border=True)
        used, idx = np.unique(faces, return_inverse=True)
        tris = idx.reshape(-1,3)
        v, _ = mi.to_game_frame(p[used], 1, turns.get(name,0))
        size = np.ptp(v,axis=0)
        print(name, "tris", len(tris), "size", size.round(3), flush=True)
        col = colours(faces)
        draw(d, v, tris, col, (330*j,0,330,372), f"{name}   {len(tris)} tris")
        draw(d, v, tris, col, (330*j,374,330,375), f"{size[0]:.2f} x 1.00 x {size[2]:.2f}", 32, 38)
        if args.install:
            rows.append(save(name,v,uv[used],tris,rgb))
    proof.save(pic)
    return rows


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sheets", nargs="+", choices=list(SHEETS))
    parser.add_argument("--turn", action="append", default=[])
    parser.add_argument("--input", type=Path)
    parser.add_argument("--yaw", type=float)
    parser.add_argument("--install", action="store_true")
    args = parser.parse_args()
    added = []
    for sheet in args.sheets:
        added.extend(prep(sheet, args))
    if added:
        manifest = Path("assets/models/manifest.json")
        data = json.loads(manifest.read_text(encoding="utf-8"))
        by_id = {row["id"]:row for row in data["models"]}
        by_id.update({row["id"]:row for row in added})
        data["models"] = list(by_id.values())
        data["region_studio"] = "Tripo grouped architectural props. See scripts/assets/split_biome_scenery.py for the approved sheets, split verification and orientation."
        manifest.write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n", encoding="utf-8", newline="\n")
