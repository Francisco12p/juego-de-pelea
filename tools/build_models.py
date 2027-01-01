"""Build stylized 3D fighters and a volumetric street stage for the Godot match."""

import math
import os

import bpy
from mathutils import Vector

ROOT = "/workspace"
OUT = os.path.join(ROOT, "models")
ASSETS = os.path.join(ROOT, "assets")


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name, color, roughness=0.55, metallic=0.0, image_path=None):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if image_path and os.path.exists(image_path):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(image_path)
        links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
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


def uv_sphere(name, radius, location, material, parent=None, segments=16, rings=10):
    mesh = bpy.data.meshes.new(name)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=radius, location=(0, 0, 0))
    tmp = bpy.context.active_object
    mesh = tmp.data
    mesh.name = name
    bpy.data.objects.remove(tmp, do_unlink=True)
    return mesh_object(name, mesh, location, material, parent)


def cylinder(name, radius, depth, location, material, parent=None, rotation=(0, 0, 0), vertices=14):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=(0, 0, 0))
    tmp = bpy.context.active_object
    mesh = tmp.data
    mesh.name = name
    bpy.data.objects.remove(tmp, do_unlink=True)
    return mesh_object(name, mesh, location, material, parent, rotation)


def cube(name, size, location, material, parent=None, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0))
    tmp = bpy.context.active_object
    mesh = tmp.data
    mesh.name = name
    bpy.data.objects.remove(tmp, do_unlink=True)
    obj = mesh_object(name, mesh, location, material, parent, rotation)
    obj.scale = size
    return obj


def apply_scale(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.select_set(False)


def shade_smooth(obj):
    if obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = True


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
    skin = mat("Skin", (0.62, 0.40, 0.27) if tattooed else (0.36, 0.22, 0.15), 0.48)
    skin_dark = mat("SkinDark", (0.42, 0.26, 0.16) if tattooed else (0.28, 0.16, 0.11), 0.5)
    ink = mat("Ink", (0.12, 0.08, 0.06), 0.7)
    jeans = mat("Jeans", (0.12, 0.12, 0.14), 0.72)
    suit = mat("Suit", (0.14, 0.22, 0.44), 0.46)
    suit_dark = mat("SuitDark", (0.09, 0.14, 0.30), 0.5)
    shirt = mat("Shirt", (0.92, 0.92, 0.94), 0.4)
    tie = mat("Tie", (0.16, 0.28, 0.58), 0.35)
    shoe = mat("Shoe", (0.05, 0.05, 0.055), 0.4)
    sole = mat("Sole", (0.86, 0.86, 0.88), 0.45)
    cap_mat = mat("Cap", (0.04, 0.04, 0.045), 0.55)
    glass = mat("Glass", (0.05, 0.05, 0.06), 0.15, 0.4)
    metal = mat("Metal", (0.72, 0.62, 0.28), 0.28, 0.85)
    hair = mat("Hair", (0.05, 0.04, 0.04), 0.6)
    cloth = jeans if tattooed else suit
    cloth_dark = jeans if tattooed else suit_dark
    arm_mat = skin if tattooed else suit

    root = empty("Fighter", (0, 0, 0))
    hips = empty("Hips", (0, 0, 0.96), root)
    torso = empty("Torso", (0, 0, 0.18), hips)
    head = empty("Head", (0, 0, 0.46), torso)

    pelvis = cube("PelvisMesh", (0.28, 0.18, 0.16), (0, 0, 0.0), cloth, hips)
    chest = cube("ChestMesh", (0.34, 0.20, 0.42), (0, 0.01, 0.22), skin if tattooed else suit, torso)
    if not tattooed:
        cube("ShirtMesh", (0.12, 0.06, 0.28), (0, 0.09, 0.20), shirt, torso)
        cube("TieMesh", (0.035, 0.02, 0.22), (0, 0.12, 0.16), tie, torso)
        cube("VestMesh", (0.22, 0.05, 0.24), (0, 0.08, 0.12), suit_dark, torso)
    else:
        cube("InkCross", (0.02, 0.01, 0.16), (0, 0.105, 0.22), ink, torso)
        cube("InkWingL", (0.10, 0.01, 0.03), (-0.07, 0.105, 0.26), ink, torso)
        cube("InkWingR", (0.10, 0.01, 0.03), (0.07, 0.105, 0.26), ink, torso)
        uv_sphere("Chain", 0.035, (0, 0.08, 0.40), metal, torso, 10, 6)

    skull = uv_sphere("Skull", 0.125, (0, 0.01, 0.12), skin, head, 18, 12)
    if tattooed:
        cube("CapTop", (0.24, 0.24, 0.08), (0, 0.0, 0.22), cap_mat, head)
        cube("CapBrim", (0.16, 0.14, 0.02), (0, 0.14, 0.18), cap_mat, head)
        cube("ShadesL", (0.07, 0.02, 0.035), (-0.045, 0.11, 0.13), glass, head)
        cube("ShadesR", (0.07, 0.02, 0.035), (0.045, 0.11, 0.13), glass, head)
        cube("Stache", (0.08, 0.015, 0.015), (0, 0.115, 0.05), hair, head)
    else:
        uv_sphere("HairMesh", 0.128, (0, -0.01, 0.16), hair, head, 14, 8)
        cube("GlassL", (0.07, 0.015, 0.04), (-0.045, 0.115, 0.13), glass, head)
        cube("GlassR", (0.07, 0.015, 0.04), (0.045, 0.115, 0.13), glass, head)

    def arm(side, sign):
        upper = empty(f"UpperArm{side}", (0.22 * sign, 0, 0.38), torso)
        cylinder(f"UpperArmMesh{side}", 0.055, 0.28, (0, 0, -0.14), arm_mat, upper)
        lower = empty(f"LowerArm{side}", (0, 0, -0.28), upper)
        cylinder(f"LowerArmMesh{side}", 0.048, 0.26, (0, 0, -0.13), arm_mat if tattooed else suit, lower)
        hand = empty(f"Hand{side}", (0, 0, -0.26), lower)
        uv_sphere(f"HandMesh{side}", 0.05, (0, 0, -0.02), skin, hand, 12, 8)
        if tattooed:
            gun = empty(f"Gun{side}", (0, 0.02, -0.04), hand)
            cube(f"GunBody{side}", (0.03, 0.12, 0.04), (0, 0.08, 0), glass, gun)
            cube(f"GunGrip{side}", (0.025, 0.03, 0.07), (0, 0.03, -0.04), mat(f"Grip{side}", (0.16, 0.12, 0.08), 0.5), gun)
            gun.hide_render = True
            gun.hide_viewport = True
        return upper

    def leg(side, sign):
        thigh = empty(f"Thigh{side}", (0.10 * sign, 0, -0.02), hips)
        cylinder(f"ThighMesh{side}", 0.075, 0.40, (0, 0, -0.20), cloth, thigh)
        shin = empty(f"Shin{side}", (0, 0, -0.40), thigh)
        cylinder(f"ShinMesh{side}", 0.062, 0.38, (0, 0, -0.19), cloth_dark, shin)
        foot = empty(f"Foot{side}", (0, 0.02, -0.38), shin)
        cube(f"FootMesh{side}", (0.09, 0.20, 0.07), (0, 0.05, -0.02), shoe, foot)
        cube(f"SoleMesh{side}", (0.095, 0.21, 0.02), (0, 0.05, -0.06), sole, foot)
        return thigh

    arm("L", -1)
    arm("R", 1)
    leg("L", -1)
    leg("R", 1)

    for obj in list(bpy.data.objects):
        shade_smooth(obj)
        if obj.type == "MESH":
            apply_scale(obj)

    # Fighting stance defaults: slight elbow bend, feet apart. Godot will override.
    bpy.data.objects["UpperArmL"].rotation_euler = (math.radians(12), 0, math.radians(8))
    bpy.data.objects["UpperArmR"].rotation_euler = (math.radians(12), 0, math.radians(-8))
    bpy.data.objects["LowerArmL"].rotation_euler = (math.radians(-25), 0, 0)
    bpy.data.objects["LowerArmR"].rotation_euler = (math.radians(-25), 0, 0)

    export_glb(os.path.join(OUT, f"fighter_{kind}.glb"))


def build_stage():
    reset_scene()
    asphalt = mat("Asphalt", (0.18, 0.17, 0.16), 0.9, image_path=os.path.join(ASSETS, "road_strip.jpg"))
    sidewalk = mat("Sidewalk", (0.42, 0.40, 0.36), 0.85)
    curb = mat("Curb", (0.55, 0.52, 0.46), 0.8)
    left_wall = mat("LeftWall", (0.72, 0.38, 0.18), 0.7, image_path=os.path.join(ASSETS, "facade_left.jpg"))
    right_wall = mat("RightWall", (0.45, 0.42, 0.38), 0.75, image_path=os.path.join(ASSETS, "facade_right.jpg"))
    teal = mat("Teal", (0.18, 0.42, 0.38), 0.65)
    orange = mat("Orange", (0.78, 0.40, 0.16), 0.6)
    roof = mat("Roof", (0.35, 0.22, 0.16), 0.7)
    metal = mat("Barricade", (0.62, 0.64, 0.66), 0.35, 0.7)
    car_blue = mat("CarBlue", (0.08, 0.28, 0.68), 0.28, 0.35)
    van_white = mat("VanWhite", (0.86, 0.86, 0.84), 0.4)
    glass = mat("Glass", (0.35, 0.5, 0.62), 0.08, 0.2)
    rubber = mat("Rubber", (0.05, 0.05, 0.05), 0.8)
    pole = mat("Pole", (0.25, 0.25, 0.26), 0.5, 0.4)
    leaf = mat("Leaf", (0.18, 0.42, 0.16), 0.7)
    trunk = mat("Trunk", (0.32, 0.22, 0.12), 0.8)
    flag_b = mat("FlagBlue", (0.05, 0.18, 0.55), 0.5)
    flag_r = mat("FlagRed", (0.7, 0.08, 0.1), 0.5)
    flag_w = mat("FlagWhite", (0.92, 0.92, 0.9), 0.5)
    hill = mat("Hill", (0.28, 0.36, 0.24), 0.9)
    flower = mat("Flower", (0.75, 0.18, 0.38), 0.55)
    yellow = mat("YellowPole", (0.85, 0.7, 0.12), 0.45)

    root = empty("Street", (0, 0, 0))

    road = cube("Road", (28, 10, 0.08), (0, 0.4, -0.04), asphalt, root)
    cube("WalkNear", (28, 1.6, 0.12), (0, 4.6, 0.02), sidewalk, root)
    cube("WalkFar", (28, 2.2, 0.14), (0, -3.6, 0.03), sidewalk, root)
    cube("CurbFar", (28, 0.18, 0.16), (0, -2.45, 0.04), curb, root)

    # Left supermarket block with balcony volume.
    cube("LeftBuilding", (7.2, 4.2, 5.4), (-7.4, -5.6, 2.7), orange, root)
    cube("LeftUpper", (7.2, 4.0, 2.2), (-7.4, -5.5, 6.4), teal, root)
    facade_l = cube("LeftFacade", (7.0, 0.08, 5.2), (-7.4, -3.46, 2.7), left_wall, root)
    cube("Balcony", (6.6, 1.3, 0.12), (-7.4, -2.7, 5.15), teal, root)
    cube("Rail", (6.6, 0.06, 0.7), (-7.4, -2.1, 5.5), metal, root)
    for i in range(7):
        cube(f"Flower{i}", (0.35, 0.25, 0.22), (-10.2 + i * 0.9, -2.35, 5.35), flower, root)
    cube("Awning", (4.2, 0.8, 0.08), (-7.2, -3.1, 3.3), mat("Awning", (0.85, 0.8, 0.7), 0.6), root)

    # Right warehouse.
    cube("RightBuilding", (7.4, 4.6, 4.6), (7.6, -5.8, 2.3), right_wall, root)
    cube("RightRoof", (7.8, 5.0, 0.18), (7.6, -5.8, 4.7), roof, root)
    cube("RightFacade", (7.2, 0.08, 4.2), (7.6, -3.46, 2.2), right_wall, root)
    cube("Hoop", (0.08, 0.08, 1.2), (8.8, -3.2, 3.6), metal, root)

    # Distant street and hills so the camera sees depth past the fighters.
    cube("FarRoad", (10, 8, 0.06), (0.4, -10.5, -0.02), asphalt, root)
    cube("HillL", (8, 3, 2.4), (-6, -16, 1.0), hill, root)
    cube("HillR", (9, 3, 2.8), (5, -16.5, 1.2), hill, root)
    cube("FarHouse", (2.2, 2.0, 2.0), (0.2, -13.5, 1.0), orange, root)

    def car(name, loc, body, length=3.6):
        cube(f"{name}Body", (length, 1.6, 0.7), (loc[0], loc[1], 0.55), body, root)
        cube(f"{name}Cab", (length * 0.48, 1.45, 0.55), (loc[0] - 0.15, loc[1], 1.1), body, root)
        cube(f"{name}Glass", (length * 0.42, 1.35, 0.4), (loc[0] - 0.15, loc[1], 1.12), glass, root)
        for wx, wy in ((-length * 0.32, 0.72), (length * 0.32, 0.72), (-length * 0.32, -0.72), (length * 0.32, -0.72)):
            cylinder(f"{name}Wheel{wx}{wy}", 0.28, 0.22, (loc[0] + wx, loc[1] + wy, 0.28), rubber, root, rotation=(math.radians(90), 0, 0))

    car("BlueCar", (5.6, -1.7, 0), car_blue, 3.5)
    car("WhiteVan", (-4.8, -2.0, 0), van_white, 4.2)

    # Barricades at the fight edges, in front of the far sidewalk.
    for side, x in (("L", -6.3), ("R", 6.3)):
        cube(f"Barricade{side}Top", (1.5, 0.08, 0.08), (x, 1.7, 0.85), metal, root)
        cube(f"Barricade{side}Mid", (1.5, 0.08, 0.08), (x, 1.7, 0.5), metal, root)
        cube(f"Barricade{side}PostA", (0.08, 0.08, 0.95), (x - 0.7, 1.7, 0.48), metal, root)
        cube(f"Barricade{side}PostB", (0.08, 0.08, 0.95), (x + 0.7, 1.7, 0.48), metal, root)

    for i, x in enumerate((-9.5, -2.2, 3.4, 10.2)):
        cylinder(f"Pole{i}", 0.08, 6.2, (x, -3.1, 3.1), pole if i % 2 == 0 else yellow, root)
        cube(f"Wire{i}", (6.4, 0.02, 0.02), (x + 3.1, -3.1, 5.8), pole, root)

    # Flags over the street.
    cylinder("FlagPole", 0.04, 4.4, (-6.6, -2.4, 6.6), pole, root)
    cube("FlagBlue", (0.7, 0.02, 0.22), (-6.2, -2.4, 8.3), flag_b, root)
    cube("FlagWhite", (0.7, 0.02, 0.18), (-6.2, -2.4, 8.08), flag_w, root)
    cube("FlagRed", (0.7, 0.02, 0.22), (-6.2, -2.4, 7.86), flag_r, root)

    for i, x in enumerate((-11.5, 11.2)):
        cylinder(f"PalmTrunk{i}", 0.12, 3.4, (x, -4.2, 1.7), trunk, root)
        for k in range(5):
            ang = k * math.tau / 5.0
            cube(
                f"PalmLeaf{i}{k}",
                (0.18, 1.3, 0.04),
                (x + math.cos(ang) * 0.5, -4.2 + math.sin(ang) * 0.5, 3.5),
                leaf,
                root,
                rotation=(math.radians(18), 0, ang),
            )

    # Tire stacks near the left curb.
    for i in range(3):
        cylinder(f"Tire{i}", 0.32, 0.18, (-9.6, -2.2, 0.12 + i * 0.2), rubber, root)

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
