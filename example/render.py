"""Build the home from a JSON file, light it, and render a transparent PNG plus pin positions.

  blender --background --factory-startup --python example/render.py -- example/home.json out
"""
import json, math, sys
from pathlib import Path

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

src, out = [Path(a) for a in sys.argv[sys.argv.index("--") + 1:][:2]]
home = json.loads(src.read_text())
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
W, D = home["size"]


def linear(hex_):
    c = [int(hex_[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c]


def material(hex_, _cache={}):
    if hex_ not in _cache:
        m = _cache[hex_] = bpy.data.materials.new(hex_)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*linear(hex_), 1)
        b.inputs["Roughness"].default_value = 0.75
    return _cache[hex_]


def box(x0, y0, x1, y1, z0, z1, color):
    # JSON is (right, back); the house is centred on the origin
    bpy.ops.mesh.primitive_cube_add(size=1, location=((x0 + x1) / 2 - W / 2, (y0 + y1) / 2 - D / 2, (z0 + z1) / 2))
    o = bpy.context.object
    o.scale = (abs(x1 - x0), abs(y1 - y0), z1 - z0)
    bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(material(color))
    return o


objs = [box(-0.15, -0.15, W + 0.15, D + 0.15, -0.5, -0.02, "#1a2233")]       # base slab
for k, f in enumerate(home["floors"]):
    objs.append(box(*f["from"], *f["to"], -0.02, 0.002 * k, f["color"]))
for k, w in enumerate(home["walls"]):                                        # tiny offsets: no flickering where walls overlap
    (x0, y0), (x1, y1), t = w["from"], w["to"], 0.06 + 0.0015 * k
    objs.append(box(x0 - t, y0 - t, x1 + t, y1 + t, -0.01, w["height"] + 0.002 * k, "#e6dcc8"))
for b in home["boxes"]:
    objs.append(box(*b["from"], *b["to"], 0.01, 0.01 + b["height"], b["color"]))

for l in home["lights"]:                                                     # warm evening lamps
    d = bpy.data.lights.new("lamp", "POINT")
    d.energy, d.color, d.shadow_soft_size = l["watts"], (1, 0.72, 0.42), 0.15
    o = bpy.data.objects.new("lamp", d)
    o.location = (l["at"][0] - W / 2, l["at"][1] - D / 2, l["height"])
    scene.collection.objects.link(o)
world = bpy.data.worlds.new("dusk")                                          # dim blue fill
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes["Background"]
bg.inputs["Color"].default_value, bg.inputs["Strength"].default_value = (0.20, 0.30, 0.60, 1), 0.35

r = scene.render
r.resolution_x, r.resolution_y, r.film_transparent = 1400, 840, True         # transparent = the cut-out
cam_data = bpy.data.cameras.new("cam")
cam_data.type = "ORTHO"                                                      # same scale everywhere: pins stay put
cam = bpy.data.objects.new("cam", cam_data)
cam.location = (-9, -11, 14)
cam.rotation_euler = (Vector((0, 0, 0.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.collection.objects.link(cam)
scene.camera = cam
bpy.context.view_layer.update()
cam_data.ortho_scale = 20
pts = [world_to_camera_view(scene, cam, o.matrix_world @ Vector(c)) for o in objs for c in o.bound_box]
xs, ys = [p.x for p in pts], [p.y for p in pts]
grow = max(max(xs) - min(xs), max(ys) - min(ys)) / 0.96                      # fit the house, keep a small margin
cam_data.ortho_scale *= grow
cam_data.shift_x = ((max(xs) + min(xs)) / 2 - 0.5) / grow
cam_data.shift_y = ((max(ys) + min(ys)) / 2 - 0.5) / grow * r.resolution_y / r.resolution_x
bpy.context.view_layer.update()

pins = {}
for name, (x, y) in home["pins"].items():
    v = world_to_camera_view(scene, cam, Vector((x - W / 2, y - D / 2, 0.05)))
    pins[name] = {"left": round(v.x * 100, 2), "top": round((1 - v.y) * 100, 2)}
(out / "pins.json").write_text(json.dumps({"size": [r.resolution_x, r.resolution_y], "pins": pins}, indent=1))

r.engine = "CYCLES"                                                          # CPU works everywhere
scene.cycles.samples, scene.cycles.use_denoising = 128, True
scene.view_settings.view_transform = "AgX"
scene.view_settings.exposure = 0.6
r.image_settings.file_format, r.image_settings.color_mode = "PNG", "RGBA"
for f in [x for x in dir(r) if x.startswith("use_stamp")]:                     # no file paths or dates inside the PNG
    setattr(r, f, False)
r.filepath = str((out / "home.png").resolve())
bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=str((out / "home.blend").resolve()))
print("PINS", pins)
