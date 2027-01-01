"""Build detailed 3D fighters and a volumetric street stage for the Godot match."""

import math
import os

import bpy

ROOT = "/workspace"
OUT = os.path.join(ROOT, "models")
TEX = os.path.join(ROOT, "assets", "tex")


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name, color, roughness=0.55, metallic=0.0, image_path=None, alpha=False, emission=None):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 2.4
    if image_path and os.path.exists(image_path):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(image_path)
        tex.interpolation = "Cubic"
        links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha:
            links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
            material.blend_method = "CLIP"
            material.alpha_threshold = 0.35
            if hasattr(material, "shadow_method"):
                material.shadow_method = "CLIP"
    return material


def link_object(obj, parent=None):
    bpy.context.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    return obj


def empty(name, location, parent=None):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_size = 0.05
    obj.location = location
    return link_object(obj, parent)


def mesh_object(name, mesh, location, material, parent=None, rotation=(0, 0, 0), scale=(1, 1, 1)):
    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    obj.rotation_euler = rotation
    obj.scale = scale
    if material is not None:
        obj.data.materials.append(material)
    return link_object(obj, parent)


def take_mesh(name):
    tmp = bpy.context.active_object
    mesh = tmp.data
    mesh.name = name
    bpy.data.objects.remove(tmp, do_unlink=True)
    return mesh


def uv_sphere(name, radius, location, material, parent=None, segments=20, rings=12, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=radius, location=(0, 0, 0))
    obj = mesh_object(name, take_mesh(name), location, material, parent, scale=scale)
    return obj


def cylinder(name, radius, depth, location, material, parent=None, rotation=(0, 0, 0), vertices=18, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=(0, 0, 0))
    return mesh_object(name, take_mesh(name), location, material, parent, rotation, scale)


def cone(name, r1, r2, depth, location, material, parent=None, rotation=(0, 0, 0), vertices=18):
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=r1, radius2=r2, depth=depth, location=(0, 0, 0))
    return mesh_object(name, take_mesh(name), location, material, parent, rotation)


def cube(name, size, location, material, parent=None, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0))
    obj = mesh_object(name, take_mesh(name), location, material, parent, rotation)
    obj.scale = size
    return obj


def torus(name, major, minor, location, material, parent=None, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major, minor_radius=minor, major_segments=20, minor_segments=8, location=(0, 0, 0)
    )
    return mesh_object(name, take_mesh(name), location, material, parent, rotation)


def quad(name, width, height, location, material, parent=None, rotation=(0, 0, 0)):
    mesh = bpy.data.meshes.new(name)
    hw, hh = width * 0.5, height * 0.5
    mesh.from_pydata(
        [(-hw, 0.0, -hh), (hw, 0.0, -hh), (hw, 0.0, hh), (-hw, 0.0, hh)],
        [],
        [(0, 1, 2, 3)],
    )
    mesh.uv_layers.new(name="UVMap")
    uv = mesh.uv_layers.active.data
    uv[0].uv = (0.0, 0.0)
    uv[1].uv = (1.0, 0.0)
    uv[2].uv = (1.0, 1.0)
    uv[3].uv = (0.0, 1.0)
    mesh.update()
    return mesh_object(name, mesh, location, material, parent, rotation)


def bent_panel(name, width, height, location, material, parent=None, bend=0.08, cols=8, rows=10):
    mesh = bpy.data.meshes.new(name)
    verts = []
    faces = []
    uvs = []
    for row in range(rows + 1):
        v = row / rows
        z = (v - 0.5) * height
        for col in range(cols + 1):
            u = col / cols
            x = (u - 0.5) * width
            y = bend * (1.0 - (x / max(width * 0.5, 0.001)) ** 2)
            verts.append((x, y, z))
    for row in range(rows):
        for col in range(cols):
            i = row * (cols + 1) + col
            faces.append((i, i + 1, i + cols + 2, i + cols + 1))
    mesh.from_pydata(verts, [], faces)
    mesh.uv_layers.new(name="UVMap")
    uv = mesh.uv_layers.active.data
    loop = 0
    for row in range(rows):
        for col in range(cols):
            corners = (
                (row / rows, 1.0 - col / cols),
                (row / rows, 1.0 - (col + 1) / cols),
                ((row + 1) / rows, 1.0 - (col + 1) / cols),
                ((row + 1) / rows, 1.0 - col / cols),
            )
            for corner in corners:
                uv[loop].uv = corner
                loop += 1
    mesh.update()
    return mesh_object(name, mesh, location, material, parent)


def apply_scale(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.select_set(False)


def shade_smooth(obj):
    if obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = True


def bevel(obj, width=0.012, segments=2):
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"


def export_glb(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_apply=True,
        export_yup=True,
    )


def build_fighter(kind):
    reset_scene()
    tattooed = kind == "tattooed"
    skin = mat("Skin", (0.72, 0.50, 0.36) if tattooed else (0.42, 0.26, 0.18), 0.48)
    jeans = mat("Jeans", (1, 1, 1), 0.78, image_path=os.path.join(TEX, "denim.png"))
    plaid = mat("Plaid", (1, 1, 1), 0.5, image_path=os.path.join(TEX, "plaid.png"))
    plaid_dark = mat("PlaidDark", (0.16, 0.24, 0.42), 0.48, image_path=os.path.join(TEX, "plaid.png"))
    shirt = mat("Shirt", (0.93, 0.93, 0.95), 0.42)
    tie = mat("Tie", (0.18, 0.32, 0.62), 0.38)
    shoe = mat("Shoe", (0.04, 0.04, 0.045), 0.38)
    leather = mat("Leather", (0.12, 0.07, 0.04), 0.4)
    sole = mat("Sole", (0.9, 0.9, 0.92), 0.42)
    cap_mat = mat("Cap", (0.03, 0.03, 0.035), 0.62)
    lens = mat("Lens", (0.02, 0.02, 0.025), 0.08, 0.55)
    frame = mat("Frame", (0.05, 0.05, 0.05), 0.3, 0.4)
    metal = mat("Metal", (0.78, 0.66, 0.28), 0.25, 0.9)
    hair = mat("Hair", (0.04, 0.03, 0.03), 0.55)
    tattoo = mat("Tattoo", (1, 1, 1), 0.5, image_path=os.path.join(TEX, "tattoo_torso.png"), alpha=True)
    face = mat(
        "Face",
        (1, 1, 1),
        0.45,
        image_path=os.path.join(TEX, "tattoo_face.png" if tattooed else "suit_face.png"),
        alpha=True,
    )
    cloth = jeans if tattooed else plaid
    arm_mat = skin if tattooed else plaid

    root = empty("Fighter", (0, 0, 0))
    hips = empty("Hips", (0, 0, 0.98), root)
    torso = empty("Torso", (0, 0, 0.16), hips)
    head = empty("Head", (0, 0.01, 0.50), torso)

    pelvis = uv_sphere("PelvisMesh", 0.15, (0, 0, 0.02), cloth, hips, 18, 10, scale=(1.15, 0.78, 0.72))
    if tattooed:
        chest = uv_sphere("ChestMesh", 0.17, (0, 0.01, 0.22), skin, torso, 22, 14, scale=(1.18, 0.78, 1.28))
        uv_sphere("PecL", 0.07, (-0.07, 0.08, 0.30), skin, torso, 12, 8, scale=(1.1, 0.7, 0.8))
        uv_sphere("PecR", 0.07, (0.07, 0.08, 0.30), skin, torso, 12, 8, scale=(1.1, 0.7, 0.8))
        bent_panel("TattooPanel", 0.36, 0.48, (0, 0.17, 0.22), tattoo, torso, bend=0.04)
        bent_panel("FacePanel", 0.42, 0.40, (0, 0.22, 0.12), face, head, bend=0.025, cols=6, rows=6)
        torus("Chain", 0.075, 0.008, (0, 0.04, 0.40), metal, torso, rotation=(math.radians(78), 0, 0))
        cube("Pendant", (0.018, 0.008, 0.04), (0, 0.12, 0.33), metal, torso)
        cylinder("CapCrown", 0.125, 0.09, (0, -0.01, 0.20), cap_mat, head, vertices=20)
        cylinder("CapBrim", 0.15, 0.016, (0, 0.08, 0.16), cap_mat, head, rotation=(math.radians(12), 0, 0), vertices=20, scale=(1.0, 1.25, 1.0))
    else:
        jacket = cube("JacketMesh", (0.40, 0.24, 0.50), (0, 0.0, 0.22), plaid, torso)
        bevel(jacket, 0.02, 2)
        cube("ShirtMesh", (0.12, 0.04, 0.30), (0, 0.12, 0.26), shirt, torso)
        cube("CollarL", (0.06, 0.02, 0.07), (-0.04, 0.13, 0.40), shirt, torso, rotation=(0, 0, math.radians(18)))
        cube("CollarR", (0.06, 0.02, 0.07), (0.04, 0.13, 0.40), shirt, torso, rotation=(0, 0, math.radians(-18)))
        cube("TieMesh", (0.035, 0.015, 0.24), (0, 0.14, 0.22), tie, torso)
        vest = cube("VestMesh", (0.24, 0.05, 0.28), (0, 0.11, 0.16), plaid_dark, torso)
        bevel(vest, 0.008, 1)
        for i, z in enumerate((0.26, 0.18, 0.10)):
            uv_sphere(f"Button{i}", 0.012, (0, 0.145, z), metal, torso, 8, 6)
        cube("LapelL", (0.07, 0.02, 0.28), (-0.08, 0.13, 0.28), plaid_dark, torso, rotation=(0, 0, math.radians(12)))
        cube("LapelR", (0.07, 0.02, 0.28), (0.08, 0.13, 0.28), plaid_dark, torso, rotation=(0, 0, math.radians(-12)))
        bent_panel("FacePanel", 0.38, 0.40, (0, 0.21, 0.13), face, head, bend=0.025, cols=6, rows=6)
        uv_sphere("HairMesh", 0.12, (0, -0.02, 0.16), hair, head, 16, 10, scale=(1.02, 1.05, 0.72))
        cube("GlassBridge", (0.03, 0.012, 0.012), (0, 0.13, 0.14), frame, head)
        cube("GlassL", (0.07, 0.012, 0.045), (-0.048, 0.132, 0.14), lens, head)
        cube("GlassR", (0.07, 0.012, 0.045), (0.048, 0.132, 0.14), lens, head)
        cube("TempleL", (0.012, 0.08, 0.012), (-0.09, 0.08, 0.14), frame, head)
        cube("TempleR", (0.012, 0.08, 0.012), (0.09, 0.08, 0.14), frame, head)

    uv_sphere("Skull", 0.09, (0, -0.02, 0.11), skin, head, 18, 12, scale=(0.9, 0.85, 1.05))
    cylinder("Neck", 0.055, 0.08, (0, 0.0, 0.02), skin, head, vertices=14)

    def arm(side, sign):
        upper = empty(f"UpperArm{side}", (0.23 * sign, 0, 0.40), torso)
        uv_sphere(f"Shoulder{side}", 0.07, (0, 0, 0), arm_mat, upper, 14, 8)
        cone(f"UpperArmMesh{side}", 0.062, 0.05, 0.28, (0, 0, -0.15), arm_mat, upper)
        if tattooed:
            cylinder(f"ArmInk{side}", 0.064, 0.22, (0, 0, -0.14), skin, upper, vertices=16)
        lower = empty(f"LowerArm{side}", (0, 0, -0.29), upper)
        uv_sphere(f"Elbow{side}", 0.048, (0, 0, 0), arm_mat if tattooed else skin, lower, 12, 8)
        cone(f"LowerArmMesh{side}", 0.05, 0.04, 0.26, (0, 0, -0.13), arm_mat if tattooed else skin, lower)
        if not tattooed:
            cylinder(f"Cuff{side}", 0.046, 0.03, (0, 0, -0.25), shirt, lower, vertices=12)
        hand = empty(f"Hand{side}", (0, 0, -0.27), lower)
        uv_sphere(f"HandMesh{side}", 0.045, (0, 0.01, -0.02), skin, hand, 12, 8, scale=(0.85, 1.15, 1.0))
        cube(f"Fingers{side}", (0.05, 0.03, 0.07), (0, 0.03, -0.06), skin, hand)
        if tattooed:
            gun = empty(f"Gun{side}", (0, 0.03, -0.02), hand)
            cube(f"GunSlide{side}", (0.028, 0.14, 0.035), (0, 0.08, 0.01), lens, gun)
            cube(f"GunGrip{side}", (0.026, 0.035, 0.08), (0, 0.02, -0.04), mat(f"Grip{side}", (0.14, 0.1, 0.07), 0.5), gun)
            gun.hide_render = True
            gun.hide_viewport = True
        return upper

    def leg(side, sign):
        thigh = empty(f"Thigh{side}", (0.10 * sign, 0, -0.02), hips)
        cone(f"ThighMesh{side}", 0.085, 0.07, 0.40, (0, 0, -0.20), cloth, thigh)
        if tattooed:
            uv_sphere(f"Rip{side}", 0.045, (0, 0.055, -0.38), skin, thigh, 10, 8, scale=(1.1, 0.45, 0.8))
        shin = empty(f"Shin{side}", (0, 0, -0.40), thigh)
        cone(f"ShinMesh{side}", 0.068, 0.052, 0.36, (0, 0, -0.18), cloth, shin)
        foot = empty(f"Foot{side}", (0, 0.02, -0.36), shin)
        shoe_mat = shoe if tattooed else leather
        cube(f"FootMesh{side}", (0.10, 0.24, 0.07), (0, 0.06, -0.02), shoe_mat, foot)
        cube(f"SoleMesh{side}", (0.105, 0.25, 0.025), (0, 0.06, -0.06), sole if tattooed else leather, foot)
        if tattooed:
            cube(f"Toe{side}", (0.09, 0.06, 0.04), (0, 0.16, -0.01), shoe, foot)
        return thigh

    arm("L", -1)
    arm("R", 1)
    leg("L", -1)
    leg("R", 1)

    for obj in list(bpy.data.objects):
        shade_smooth(obj)
        if obj.type == "MESH":
            apply_scale(obj)

    bpy.data.objects["UpperArmL"].rotation_euler = (math.radians(16), 0, math.radians(10))
    bpy.data.objects["UpperArmR"].rotation_euler = (math.radians(16), 0, math.radians(-10))
    bpy.data.objects["LowerArmL"].rotation_euler = (math.radians(-28), 0, 0)
    bpy.data.objects["LowerArmR"].rotation_euler = (math.radians(-28), 0, 0)

    export_glb(os.path.join(OUT, f"fighter_{kind}.glb"))


def person(name, loc, shirt, skin, root, arms_up=False):
    cube(f"{name}Body", (0.28, 0.16, 0.42), (loc[0], loc[1], loc[2] + 0.55), shirt, root)
    uv_sphere(f"{name}Head", 0.09, (loc[0], loc[1], loc[2] + 0.86), skin, root, 10, 8)
    cube(f"{name}LegL", (0.08, 0.08, 0.32), (loc[0] - 0.06, loc[1], loc[2] + 0.16), mat(f"{name}Pants", (0.12, 0.14, 0.22), 0.7), root)
    cube(f"{name}LegR", (0.08, 0.08, 0.32), (loc[0] + 0.06, loc[1], loc[2] + 0.16), mat(f"{name}PantsB", (0.12, 0.14, 0.22), 0.7), root)
    if arms_up:
        cube(f"{name}ArmL", (0.06, 0.06, 0.28), (loc[0] - 0.18, loc[1], loc[2] + 0.78), shirt, root, rotation=(0, 0, math.radians(25)))
        cube(f"{name}ArmR", (0.06, 0.06, 0.28), (loc[0] + 0.18, loc[1], loc[2] + 0.78), shirt, root, rotation=(0, 0, math.radians(-25)))


def car(name, loc, body, root, length=3.6, van=False):
    glass = mat(f"{name}Glass", (0.25, 0.38, 0.48), 0.06, 0.15)
    rubber = mat(f"{name}Rubber", (0.04, 0.04, 0.04), 0.85)
    hub = mat(f"{name}Hub", (0.7, 0.7, 0.72), 0.3, 0.8)
    light = mat(f"{name}Light", (0.9, 0.9, 0.75), 0.2, emission=(1.0, 0.95, 0.7))
    dark = mat(f"{name}Dark", (0.05, 0.05, 0.06), 0.4)
    hull = cube(f"{name}Body", (length, 1.7, 0.62), (loc[0], loc[1], 0.52), body, root)
    bevel(hull, 0.04, 2)
    cabin_len = length * (0.72 if van else 0.46)
    cabin = cube(f"{name}Cab", (cabin_len, 1.55, 0.62 if van else 0.52), (loc[0] - (0.1 if van else 0.2), loc[1], 1.08 if van else 1.05), body, root)
    bevel(cabin, 0.03, 2)
    cube(f"{name}Windshield", (cabin_len * 0.86, 1.42, 0.42 if van else 0.36), (loc[0] - (0.1 if van else 0.2), loc[1], 1.1), glass, root)
    cube(f"{name}BumperF", (0.12, 1.72, 0.16), (loc[0] + length * 0.5, loc[1], 0.32), dark, root)
    cube(f"{name}BumperR", (0.12, 1.72, 0.16), (loc[0] - length * 0.5, loc[1], 0.32), dark, root)
    cube(f"{name}LampL", (0.06, 0.22, 0.12), (loc[0] + length * 0.48, loc[1] + 0.55, 0.55), light, root)
    cube(f"{name}LampR", (0.06, 0.22, 0.12), (loc[0] + length * 0.48, loc[1] - 0.55, 0.55), light, root)
    for wx, wy in ((-length * 0.30, 0.78), (length * 0.30, 0.78), (-length * 0.30, -0.78), (length * 0.30, -0.78)):
        cylinder(f"{name}Wheel{wx}{wy}", 0.30, 0.22, (loc[0] + wx, loc[1] + wy, 0.30), rubber, root, rotation=(math.radians(90), 0, 0), vertices=16)
        cylinder(f"{name}Hub{wx}{wy}", 0.14, 0.24, (loc[0] + wx, loc[1] + wy, 0.30), hub, root, rotation=(math.radians(90), 0, 0), vertices=12)


def build_stage():
    reset_scene()
    asphalt = mat("Asphalt", (1, 1, 1), 0.92, image_path=os.path.join(TEX, "asphalt.png"))
    road_photo = mat("RoadPhoto", (1, 1, 1), 0.9, image_path=os.path.join(TEX, "road.jpg"))
    sidewalk = mat("Sidewalk", (0.55, 0.52, 0.46), 0.86)
    curb = mat("Curb", (0.68, 0.64, 0.56), 0.8)
    orange = mat("Orange", (0.78, 0.36, 0.14), 0.72)
    teal = mat("Teal", (0.12, 0.38, 0.34), 0.66)
    concrete = mat("Concrete", (0.46, 0.44, 0.4), 0.82)
    roof = mat("Roof", (1, 1, 1), 0.55, 0.35, image_path=os.path.join(TEX, "corrugate.png"))
    metal = mat("Barricade", (0.66, 0.68, 0.7), 0.32, 0.75)
    car_blue = mat("CarBlue", (0.07, 0.28, 0.72), 0.22, 0.4)
    van_white = mat("VanWhite", (0.88, 0.88, 0.86), 0.38)
    glass = mat("Glass", (0.3, 0.48, 0.6), 0.06, 0.15)
    rubber = mat("Rubber", (0.05, 0.05, 0.05), 0.82)
    pole = mat("Pole", (0.28, 0.28, 0.3), 0.48, 0.45)
    leaf = mat("Leaf", (0.16, 0.4, 0.14), 0.7)
    trunk = mat("Trunk", (0.34, 0.22, 0.12), 0.82)
    flag_b = mat("FlagBlue", (0.05, 0.18, 0.55), 0.5)
    flag_r = mat("FlagRed", (0.72, 0.08, 0.1), 0.5)
    flag_w = mat("FlagWhite", (0.93, 0.93, 0.9), 0.5)
    hill = mat("Hill", (0.3, 0.38, 0.24), 0.9)
    flower = mat("Flower", (0.78, 0.2, 0.4), 0.55)
    yellow = mat("YellowPole", (0.86, 0.7, 0.12), 0.42)
    green_pole = mat("GreenPole", (0.12, 0.45, 0.2), 0.45)
    sign = mat("Sign", (1, 1, 1), 0.45, image_path=os.path.join(TEX, "shop_sign.jpg"))
    white = mat("White", (0.9, 0.9, 0.88), 0.5)
    door = mat("Door", (0.82, 0.82, 0.8), 0.45)
    skin_a = mat("CrowdSkinA", (0.62, 0.42, 0.3), 0.5)
    skin_b = mat("CrowdSkinB", (0.4, 0.25, 0.18), 0.5)
    shirts = [
        mat("ShirtR", (0.7, 0.12, 0.12), 0.55),
        mat("ShirtY", (0.85, 0.7, 0.15), 0.55),
        mat("ShirtW", (0.9, 0.9, 0.88), 0.55),
        mat("ShirtB", (0.15, 0.28, 0.6), 0.55),
        mat("ShirtG", (0.15, 0.45, 0.28), 0.55),
    ]

    root = empty("Street", (0, 0, 0))

    cube("Road", (30, 11, 0.08), (0, 0.5, -0.04), asphalt, root)
    cube("WalkNear", (30, 1.8, 0.12), (0, 4.8, 0.02), sidewalk, root)
    cube("WalkFar", (30, 2.4, 0.16), (0, -3.7, 0.04), sidewalk, root)
    cube("CurbFar", (30, 0.16, 0.18), (0, -2.4, 0.06), curb, root)
    cube("Line", (30, 0.08, 0.01), (0, 2.3, 0.02), white, root)

    # Left supermarket: volume, openings, balcony, sign.
    cube("LeftBuilding", (5.4, 4.2, 4.4), (-3.6, -6.2, 2.2), orange, root)
    cube("LeftUpper", (5.4, 4.0, 1.35), (-3.6, -6.1, 4.85), teal, root)
    cube("LeftSide", (0.28, 4.2, 5.9), (-6.4, -6.2, 2.95), orange, root)
    cube("ShopDoor", (1.4, 0.14, 2.2), (-3.5, -4.02, 1.2), door, root)
    cube("DoorFrameL", (0.1, 0.16, 2.3), (-4.25, -3.96, 1.22), white, root)
    cube("DoorFrameR", (0.1, 0.16, 2.3), (-2.75, -3.96, 1.22), white, root)
    for i, x in enumerate((-5.5, -4.7)):
        cube(f"Win{i}", (0.66, 0.1, 0.86), (x, -3.98, 2.45), glass, root)
        cube(f"WinFrame{i}", (0.78, 0.08, 0.98), (x, -3.94, 2.45), white, root)
    cube("AC", (0.66, 0.32, 0.42), (-5.2, -3.82, 3.3), white, root)
    cube("ShopSign", (2.6, 0.08, 0.95), (-3.4, -3.98, 3.55), sign, root)
    cube("Awning", (3.8, 1.0, 0.08), (-3.5, -3.5, 3.05), white, root, rotation=(math.radians(8), 0, 0))
    cube("Balcony", (5.1, 1.4, 0.14), (-3.5, -3.35, 3.85), teal, root)
    for i in range(10):
        cylinder(f"Baluster{i}", 0.025, 0.62, (-5.8 + i * 0.5, -2.7, 4.18), metal, root, vertices=8)
    cube("RailTop", (5.0, 0.05, 0.05), (-3.5, -2.7, 4.5), metal, root)
    for i in range(6):
        cube(f"Flower{i}", (0.3, 0.2, 0.18), (-5.6 + i * 0.75, -2.95, 3.98), flower, root)
    for i, x in enumerate((-5.6, -4.8, -4.0, -3.2, -2.4)):
        person(f"Balcony{i}", (x, -3.2, 3.92), shirts[i % 5], skin_a if i % 2 == 0 else skin_b, root, arms_up=i % 2 == 0)

    # Right warehouse with corrugated roof and hoop.
    cube("RightBuilding", (5.6, 4.4, 4.2), (3.8, -6.3, 2.1), concrete, root)
    cube("RightSide", (0.28, 4.4, 4.4), (6.7, -6.3, 2.2), concrete, root)
    for i in range(14):
        cube(f"RoofRib{i}", (5.9, 0.12, 0.08), (3.8, -8.2 + i * 0.32, 4.35), roof, root)
    cube("RightRoof", (6.0, 4.8, 0.08), (3.8, -6.3, 4.28), roof, root)
    cube("HoopBoard", (0.08, 0.7, 0.5), (4.8, -4.0, 3.35), white, root)
    torus("HoopRing", 0.22, 0.02, (4.8, -3.7, 3.1), mat("Hoop", (0.8, 0.2, 0.08), 0.4), root, rotation=(math.radians(90), 0, 0))
    cube("Shutter", (2.0, 0.1, 2.1), (2.8, -4.02, 1.15), metal, root)
    for i, x in enumerate((2.6, 3.5, 4.4, 5.3)):
        person(f"RightCrowd{i}", (x, -2.9, 0.16), shirts[(i + 2) % 5], skin_b if i % 2 else skin_a, root, arms_up=True)

    cube("FarRoad", (8, 16, 0.06), (0.2, -12.0, -0.02), asphalt, root)
    cube("HillL", (9, 3.2, 2.6), (-6.5, -18, 1.1), hill, root)
    cube("HillR", (10, 3.2, 3.0), (5.5, -18.4, 1.3), hill, root)
    for i, x in enumerate((-2.4, 0.4, 2.6)):
        cube(f"FarHouse{i}", (1.8, 1.6, 1.8 + i * 0.2), (x, -14.2 - i * 0.3, 0.95), orange if i != 1 else teal, root)

    car("BlueCar", (-5.2, -2.15, 0), car_blue, root, 3.5)
    car("WhiteVan", (4.4, -2.35, 0), van_white, root, 4.3, van=True)
    car("FarCar", (1.2, -8.5, 0), mat("FarCar", (0.15, 0.16, 0.18), 0.35), root, 3.2)

    for side, x in (("L", -6.3), ("R", 6.3)):
        cube(f"Barricade{side}Top", (1.6, 0.06, 0.06), (x, 1.85, 0.92), metal, root)
        cube(f"Barricade{side}Mid", (1.6, 0.06, 0.06), (x, 1.85, 0.55), metal, root)
        cube(f"Barricade{side}Low", (1.6, 0.06, 0.06), (x, 1.85, 0.28), metal, root)
        for px in (-0.75, 0.75):
            cylinder(f"Barricade{side}Post{px}", 0.035, 1.05, (x + px, 1.85, 0.52), metal, root, vertices=8)
            cube(f"Barricade{side}Foot{px}", (0.28, 0.4, 0.05), (x + px, 1.85, 0.04), yellow, root)

    for i, x in enumerate((-9.8, -2.4, 3.6, 10.4)):
        shaft = green_pole if i == 0 else (yellow if i % 2 else pole)
        cylinder(f"Pole{i}", 0.09, 6.4, (x, -3.15, 3.2), shaft, root, vertices=10)
        cube(f"Cross{i}", (0.08, 0.9, 0.08), (x, -3.15, 6.1), pole, root)
    for w, z in enumerate((5.7, 5.95, 6.2)):
        cube(f"Wire{w}", (22, 0.015, 0.015), (0.2, -3.15, z), pole, root)

    cylinder("FlagPole", 0.035, 3.2, (-4.6, -2.5, 7.4), pole, root, vertices=8)
    cube("FlagBlue", (0.85, 0.02, 0.24), (-4.15, -2.5, 8.7), flag_b, root)
    cube("FlagWhite", (0.85, 0.02, 0.18), (-4.15, -2.5, 8.48), flag_w, root)
    cube("FlagRed", (0.85, 0.02, 0.24), (-4.15, -2.5, 8.26), flag_r, root)

    for i, x in enumerate((-12.0, 12.0)):
        cylinder(f"PalmTrunk{i}", 0.14, 3.8, (x, -4.4, 1.9), trunk, root, vertices=10)
        for k in range(7):
            ang = k * math.tau / 7.0
            cube(
                f"PalmLeaf{i}{k}",
                (0.16, 1.6, 0.03),
                (x + math.cos(ang) * 0.7, -4.4 + math.sin(ang) * 0.7, 3.85),
                leaf,
                root,
                rotation=(math.radians(22), 0, ang),
            )

    for i in range(4):
        torus(f"Tire{i}", 0.28, 0.08, (-10.0, -2.15, 0.16 + i * 0.18), rubber, root)

    cube("Trash", (0.4, 0.4, 0.7), (-9.2, -2.3, 0.4), mat("Trash", (0.12, 0.14, 0.12), 0.7), root)
    cylinder("MotoWheel", 0.22, 0.1, (-8.2, -2.0, 0.22), rubber, root, rotation=(math.radians(90), 0, 0))
    cube("MotoBody", (0.7, 0.22, 0.28), (-8.2, -2.0, 0.42), mat("Moto", (0.55, 0.08, 0.08), 0.35, 0.3), root)

    for obj in list(bpy.data.objects):
        if obj.type == "MESH":
            apply_scale(obj)

    export_glb(os.path.join(OUT, "street_stage.glb"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    build_fighter("tattooed")
    build_fighter("suit")
    build_stage()
    print("exported models")
