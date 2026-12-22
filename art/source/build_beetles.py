"""Build the editable beetle and its Godot asset with Blender in background mode."""
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Vector

SOURCE_DIRECTORY = Path(__file__).resolve().parent
ART_DIRECTORY = SOURCE_DIRECTORY.parent
SPECIES = next((name for name in ("stag", "bombardier", "scout") if "--" + name in sys.argv), "rhinoceros")
IS_STAG = SPECIES == "stag"
IS_BOMBARDIER = SPECIES == "bombardier"
IS_SCOUT = SPECIES == "scout"

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

def material(name, color, roughness=0.56, metallic=0.0):
    result = bpy.data.materials.new(name)
    result.diffuse_color = (*color, 1.0)
    result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return result

paint = material("TeamPaint", (0.93, 0.46, 0.036), 0.42, 0.16)
ink = material("Charcoal enamel", (0.035, 0.046, 0.049), 0.42, 0.13)
ivory = material("Ivory enamel", (0.86, 0.73, 0.51), 0.52, 0.07)
chitin = material("Brown chitin", (0.14, 0.077, 0.039), 0.64)
metal = material("Exposed metal", (0.28, 0.23, 0.17), 0.47, 0.36)
eye = material("Eye", (0.008, 0.014, 0.014), 0.22)

def group(name):
    result = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(result)
    return result

body = group("BeetleBody")
horn = group("StripedT")
shoe = group("LowShoe")

def finish(obj, name, surface, parent, smooth=True):
    obj.name = name
    obj.parent = parent
    obj.data.materials.append(surface)
    if smooth:
        for face in obj.data.polygons:
            face.use_smooth = True
    return obj

def ellipsoid(name, center, scales, surface, parent):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, location=center)
    bpy.context.object.scale = scales
    return finish(bpy.context.object, name, surface, parent)

def segment(name, start, end, radius_start, radius_end, surface, parent):
    direction = Vector(end) - Vector(start)
    bpy.ops.mesh.primitive_cone_add(
        vertices=12, radius1=radius_start, radius2=radius_end,
        depth=direction.length, location=(Vector(start) + Vector(end)) / 2,
    )
    obj = bpy.context.object
    obj.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
    return finish(obj, name, surface, parent)

def mesh_object(name, vertices, faces, surface, parent, smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return finish(obj, name, surface, parent, smooth)

def sweep(name, points, radii, surface, parent, reference=(0, 0, 1),
          band_materials=None, sides=18):
    """Make a continuous tapered shell or chitin part through a set of rings."""
    centers = [Vector(point) for point in points]
    vertices = []
    for index, center in enumerate(centers):
        tangent = (centers[min(index + 1, len(centers) - 1)] - centers[max(0, index - 1)]).normalized()
        normal = Vector(reference).cross(tangent).normalized()
        binormal = tangent.cross(normal)
        width, depth = radii[index]
        for side in range(sides):
            angle = side * math.tau / sides
            vertices.append(center + normal * (math.cos(angle) * width)
                            + binormal * (math.sin(angle) * depth))
    faces = []
    for index in range(len(centers) - 1):
        for side in range(sides):
            other = (side + 1) % sides
            faces.append((index * sides + side, index * sides + other,
                          (index + 1) * sides + other, (index + 1) * sides + side))
    faces.extend([tuple(reversed(range(sides))), tuple(range(len(vertices) - sides, len(vertices)))])
    part = mesh_object(name, vertices, faces, surface, parent, True)
    if band_materials:
        for material_item in dict.fromkeys(band_materials):
            if part.data.materials.find(material_item.name) < 0:
                part.data.materials.append(material_item)
        for index, face in enumerate(part.data.polygons[:-2]):
            face.material_index = part.data.materials.find(band_materials[index // sides].name)
    return part

def jaw_curve(points, widths):
    """Subdivide the bends while preserving the original pivot and tip."""
    vectors = [Vector(point) for point in points]
    samples = [vectors[0]]
    radii = [widths[0]]
    for index in range(len(vectors) - 1):
        a = vectors[max(0, index - 1)]
        b, c = vectors[index:index + 2]
        d = vectors[min(len(vectors) - 1, index + 2)]
        for step in range(1, 5):
            t = step / 4
            samples.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                                  + (-a + 3 * b - 3 * c + d) * t * t * t))
            radii.append(widths[index] + (widths[index + 1] - widths[index]) * t)
    return samples, radii

ellipsoid("Abdomen", (-0.55, 0, 0.43), (0.67, 0.46, 0.265), chitin, body)
pronotum_width = 0.33 if IS_SCOUT else (0.37 if IS_BOMBARDIER else 0.46)
sweep("Pronotum", [(x, 0, z) for x, z in
                   [(-0.25, 0.54), (-0.20, 0.55), (-0.10, 0.565), (0.06, 0.584),
                    (0.29, 0.60), (0.47, 0.587), (0.56, 0.56), (0.61, 0.55)]],
      [(pronotum_width * width, height) for width, height in
       [(0.51, 0.13), (0.82, 0.20), (0.99, 0.255), (1.0, 0.285),
        (0.94, 0.26), (0.80, 0.204), (0.67, 0.171), (0.46, 0.13)]], paint, body)
sweep("Head capsule", [(0.37, 0, 0.52), (0.49, 0, 0.52), (0.66, 0, 0.54),
                       (0.81, 0, 0.53), (0.92, 0, 0.49)],
      [(0.22, 0.13), (0.28, 0.17), (0.31 if IS_STAG else 0.265, 0.181),
       (0.25, 0.144), (0.14, 0.077)], paint if IS_STAG else chitin, body)
if SPECIES == "rhinoceros":
    ellipsoid("Horn mount", (0.70, 0, 0.63), (0.22, 0.20, 0.115), paint, body)

def shell_point(band, angle, lift=0.0):
    longitudinal = band + 0.125 * (1.0 - abs(math.cos(angle)))
    x = -1.24 + 1.29 * longitudinal
    width = math.sqrt(max(0.0, 1.0 - (2.0 * longitudinal - 1.0) ** 2))
    return (x, (0.51 * width + lift) * math.cos(angle),
            0.47 + (0.46 * width + lift) * math.sin(angle))

# Smoothed sides of the enamel shell and patterned strips on the visible dome.
ellipsoid("Elytra undercoat", (-0.595, 0, 0.47), (0.645, 0.509, 0.457), paint if IS_STAG or IS_SCOUT else ink, body)
bands = [0.20, 0.57] if IS_BOMBARDIER else ([0.12, 0.76] if IS_STAG else [0.11, 0.25, 0.39, 0.53, 0.67, 0.81])
for row, band in enumerate([] if IS_SCOUT else bands):
    vertices = [shell_point(band + across * 0.022, angle * math.pi / 30, 0.004)
                for across in range(5) for angle in range(31)]
    faces = [(a * 31 + b, a * 31 + b + 1, (a + 1) * 31 + b + 1, (a + 1) * 31 + b)
             for a in range(4) for b in range(30)]
    mesh_object(f"Elytra stripe {row}", vertices, faces, ivory, body, True)

if IS_SCOUT:
    for side in (-1, 1):
        for index, (band, angle) in enumerate([(0.21, 0.46), (0.44, 0.72), (0.74, 0.51)]):
            angle = angle if side > 0 else math.pi - angle
            points = [shell_point(band, angle, 0.007)]
            for step in range(12):
                arc = step * math.tau / 12
                points.append(shell_point(
                    band + 0.062 * math.cos(arc) + 0.019 * math.sin(arc),
                    angle + (0.21 + index * 0.02) * math.sin(arc), 0.007))
            faces = [(0, 1 + (step + 1) % 12, 1 + step) for step in range(12)]
            mesh_object("Ivory elytra marking", points, faces, ivory, body, True)

seam_points = [shell_point(i / 50, math.pi / 2, 0.009) for i in range(-4, 44)]
sweep("Elytra seam", seam_points, [(0.010, 0.008)] * len(seam_points), ink, body)
for angle in (0.12, math.pi - 0.12):
    edge = [shell_point(i / 50, angle, 0.008) for i in range(5, 47)]
    sweep("Elytra lower edge", edge, [(0.019, 0.014)] * len(edge), chitin, body)
rng = random.Random(463)
chips = []
for _ in range(42):
    band = rng.uniform(0.12, 0.78)
    angle = rng.uniform(0.11, math.pi - 0.11)
    span = rng.uniform(0.009, 0.025)
    chips.extend([shell_point(band + dx, angle + dy, 0.009) for dx, dy in
                  [(-span, 0), (span * 0.4, -0.035), (span, 0.018), (-span * 0.4, 0.047)]])
mesh_object("Chipped enamel", chips, [tuple(reversed(range(i, i + 4))) for i in range(0, len(chips), 4)], metal, body)

for side in [-1, 1]:
    eye_size = (0.112, 0.083, 0.109) if IS_SCOUT else (0.085, 0.062, 0.076)
    ellipsoid("Compound eye", (0.72, side * 0.234, 0.55), eye_size, eye, body)
    for index, (x, reach) in enumerate([(0.38, 0.33), (-0.04, -0.02), (-0.46, -0.48)]):
        root = (x, side * 0.25, 0.44)
        knee = (x + reach * 0.45, side * (0.58 + index * 0.035), 0.38)
        ankle = (x + reach, side * (0.72 + index * 0.035), 0.075)
        if IS_SCOUT:
            knee = (knee[0], knee[1] * 1.18, 0.43)
            ankle = (x + reach * 1.23, ankle[1] * 1.19, ankle[2])
        toe = (ankle[0] + 0.12, ankle[1] + side * 0.045, 0.015)
        leg = group(f"Leg_{0 if side < 0 else 1}_{index}")
        leg.parent = body
        for label, point in [("Hip", root), ("Knee", knee), ("Ankle", ankle), ("Toe", toe)]:
            marker = group(f"{leg.name}_{label}")
            marker.parent = leg
            marker.location = point
        segment(f"{leg.name}_Femur", root, knee, 0.095, 0.066, chitin, leg)
        ellipsoid(f"{leg.name}_KneeJoint", knee, (0.072, 0.072, 0.068), metal, leg)
        segment(f"{leg.name}_Tibia", knee, ankle, 0.057, 0.033, chitin, leg)
        segment(f"{leg.name}_Tarsus", ankle, toe, 0.038, 0.018, ink, leg)
    base = (0.72, side * 0.195, 0.62)
    bend = (0.91, side * 0.29, 0.77)
    elbow = (1.0, side * 0.41, 0.787)
    tip = (1.15, side * 0.44, 0.84)
    sweep("Antenna", [base, bend, elbow, tip],
          [(0.029, 0.029), (0.023, 0.023), (0.019, 0.019), (0.009, 0.009)], chitin, body)
    for index in range(2 if IS_STAG else 1):
        x, y, z = tip
        segment("Antennal lamella", (x - index * 0.045, y, z - index * 0.027),
                (x + 0.033 - index * 0.045, y + side * 0.052, z + 0.016 - index * 0.027),
                0.023, 0.010, chitin, body)

if IS_STAG:
    jaw_enamel = material("Mandible enamel", (0.21, 0.065, 0.03), 0.43, 0.15)
    for side in [-1, 1]:
        jaw = group("JawNear" if side < 0 else "JawFar")
        jaw.parent = body
        jaw.location = (0.79, side * 0.17, 0.52)
        curve = [(0.0, 0.0, 0.0), (0.20, side * 0.18, 0.035),
                 (0.43, side * 0.22, 0.095), (0.68, side * 0.16, 0.14),
                 (0.90, side * 0.01, 0.17), (1.01, -side * 0.10, 0.17)]
        widths = [0.105, 0.102, 0.089, 0.070, 0.045, 0.014]
        path, radii = jaw_curve(curve, widths)
        sweep("Mandible", path, [(radius, radius * 0.74) for radius in radii], jaw_enamel, jaw)
        for index in [2, 3]:
            x, y, z = curve[index]
            segment("Inner tooth", (x, y, z), (x + 0.09, y - side * 0.16, z + 0.007),
                    0.059, 0.013, jaw_enamel, jaw)
        ellipsoid("Hinge cap", (0.03, side * 0.04, 0.05), (0.117, 0.083, 0.070), metal, jaw)
        ellipsoid("Clamp insert", (0.66, side * 0.115, 0.17), (0.13, 0.07, 0.044), ivory, jaw)
elif IS_BOMBARDIER:
    body.scale = (0.94, 0.71, 0.79)
    ellipsoid("Abdominal tip", (-1.23, 0, 0.40), (0.24, 0.20, 0.13), chitin, body)
    vent = material("Rear vent", (0.25, 0.07, 0.025), 0.56)
    wide = group("WideVent")
    narrow = group("NarrowVent")
    wide.parent = body
    narrow.parent = body
    ellipsoid("Wide vent", (-1.39, 0, 0.40), (0.12, 0.22, 0.079), vent, wide)
    ellipsoid("Wide vent trim", (-1.43, 0, 0.40), (0.084, 0.19, 0.049), paint, wide)
    segment("Narrow vent", (-1.34, 0, 0.40), (-1.58, 0, 0.44), 0.12, 0.064, vent, narrow)
    segment("Narrow vent trim", (-1.51, 0, 0.427), (-1.56, 0, 0.436), 0.081, 0.073, paint, narrow)
elif IS_SCOUT:
    body.scale = (0.95, 0.76, 0.71)
    for side in (-1, 1):
        sweep("Short mandible", [(0.8, side * 0.12, 0.5), (0.99, side * 0.15, 0.46),
                                  (1.09, side * 0.08, 0.465)],
              [(0.058, 0.048), (0.047, 0.034), (0.008, 0.008)], chitin, body)
else:
    horn_axis = [(0.70, 0, 0.62), (0.83, 0, 0.82), (0.93, 0, 1.02),
                 (0.99, 0, 1.21), (1.01, 0, 1.39), (1.00, 0, 1.54)]
    axis_width = [0.151, 0.130, 0.111, 0.093, 0.077, 0.065]
    path, radii = jaw_curve(horn_axis, axis_width)
    sweep("Striped horn", path, [(radius, radius * 0.89) for radius in radii], paint, horn,
          reference=(0, 1, 0), band_materials=[paint if index // 4 % 2 == 0 else ink
                                               for index in range(len(path) - 1)])
    crossbar = [(0.62, -0.19, 1.53), (0.79, -0.12, 1.625), (1.0, 0, 1.55),
                (1.21, 0.12, 1.625), (1.38, 0.19, 1.53)]
    path, radii = jaw_curve(crossbar, [0.023, 0.081, 0.097, 0.081, 0.019])
    sweep("Forked T crossbar", path, [(radius, radius * 0.74) for radius in radii], ink, horn)

    segment("Low horn", (0.69, 0, 0.62), (1.13, 0, 0.31), 0.15, 0.088, chitin, shoe)
    ellipsoid("Low shoe", (1.24, 0, 0.271), (0.30, 0.26, 0.093), paint, shoe)
    ellipsoid("Shoe wear edge", (1.42, 0, 0.242), (0.17, 0.25, 0.052), ink, shoe)
    for side in [-1, 1]:
        ellipsoid("Shoe fastener", (1.21, side * 0.15, 0.34), (0.048, 0.048, 0.023), metal, shoe)

bpy.ops.object.select_all(action="DESELECT")
# Each assembly can be toggled as a unit in the Blender Outliner.
for assembly, label in [(body, "Tělo"), (horn, "Pruhované T"), (shoe, "Nízká patka")]:
    collection = bpy.data.collections.new(label)
    bpy.context.scene.collection.children.link(collection)
    for obj in [assembly, *assembly.children_recursive]:
        for old_collection in list(obj.users_collection):
            old_collection.objects.unlink(obj)
        collection.objects.link(obj)
shoe_layer = bpy.context.view_layer.layer_collection.children["Nízká patka"]
shoe_layer.hide_viewport = True
if IS_BOMBARDIER:
    narrow.children[0].hide_set(True)
    narrow.children[1].hide_set(True)
for area in bpy.context.screen.areas:
    if area.type == "VIEW_3D":
        view = area.spaces.active.region_3d
        view.view_rotation = Vector((0.05, -1.0, 0.22)).to_track_quat("Z", "Y")
        view.view_distance = 4.7
        view.view_location = (0.05, 0, 0.76)
        area.spaces.active.shading.color_type = "MATERIAL"
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE_DIRECTORY / f"{SPECIES}.blend"))
shoe_layer.hide_viewport = False
if IS_BOMBARDIER:
    for component in narrow.children:
        component.hide_set(False)
bpy.ops.export_scene.gltf(filepath=str(ART_DIRECTORY / f"{SPECIES}.glb"), export_format="GLB")
