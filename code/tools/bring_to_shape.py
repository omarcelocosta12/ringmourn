"""Gives the common, epic and legendary sets the body and the face the director approved in the rare one.

The packs those sets were first built from are no longer offered, and are not needed: every set has
the same skeleton and the same pieces. The armour takes the official proportions (one smooth field,
see `proportions.py`), the skin, eyes, brows and beard come from the approved rare model, and all of
it is painted into one texture again.

Run: blender -b --factory-startup --python tools/art/bring_to_shape.py -- <common|epic|legendary> <man|woman> <old.glb> <approved.glb> <out.glb>
With the `bpy` package: python tools/art/bring_to_shape.py -- ...
"""

import os
import sys

import bpy  # isort: skip  (as a package, it brings the other modules)
import bmesh
from mathutils import Vector

sys.path.append(os.path.dirname(__file__))
os.environ["SHAPE"] = "sample"
import kit  # noqa: E402
import proportions  # noqa: E402

SET, WHO, OLD, APPROVED, OUT = sys.argv[sys.argv.index("--") + 1 :]
MAN = WHO == "man"
BROW = 1.7 if MAN else 1.63  # about where the eyes are
NAME = "Warrior" if MAN else "WarriorWoman"
# Plates over the hips of the man stood too near his legs: see `hip` in build_warrior.py.
HIPS = (0.226 / 0.208, 0.194 / 0.168)


def bring(path):
    before = set(bpy.data.objects)
    # Keeps the axes of the bones as they are in the file: the clips of the game depend on them.
    bpy.ops.import_scene.gltf(filepath=path, bone_heuristic="BLENDER")
    fresh = [o for o in bpy.data.objects if o not in before]
    rig = next(o for o in fresh if o.type == "ARMATURE")
    meshes = {o.name.split(".")[0]: o for o in fresh if o.type == "MESH" and o.find_armature() == rig}
    for obj in fresh:
        if obj.type == "MESH" and obj not in meshes.values():
            bpy.data.objects.remove(obj)
    return rig, meshes[NAME], meshes.get("Glow")


def pieces(obj):
    """Faces that hang together, counting corners in the same place as one."""
    mesh, spots, above = obj.data, {}, []

    def top(a):
        while above[a] != a:
            above[a] = above[above[a]]
            a = above[a]
        return a

    ids = []
    for vertex in mesh.vertices:
        key = tuple(round(c, 5) for c in vertex.co)
        if key not in spots:
            spots[key] = len(above)
            above.append(len(above))
        ids.append(spots[key])
    for face in mesh.polygons:
        first = top(ids[face.vertices[0]])
        for other in face.vertices[1:]:
            above[top(ids[other])] = first
    found = {}
    for face in mesh.polygons:
        found.setdefault(top(ids[face.vertices[0]]), []).append(face.index)
    return [Piece(obj, faces) for faces in found.values()]


class Piece:
    def __init__(self, obj, faces):
        self.faces = faces
        self.verts = {v for f in faces for v in obj.data.polygons[f].vertices}
        points = [obj.data.vertices[v].co for v in self.verts]
        self.low = Vector(min(p[k] for p in points) for k in range(3))
        self.high = Vector(max(p[k] for p in points) for k in range(3))

    def kind(self):
        """What of the person this is, or "" for something worn."""
        low, high, size = self.low, self.high, self.high - self.low
        if high.z > 1.7 and low.z < 1.55 and size.z > 0.3 and len(self.faces) > 2000 and high.y < 0.2:
            return "skin"
        if MAN and len(self.faces) > 900 and 1.5 < low.z < 1.6 and high.z < 1.72 and size.x < 0.2 and high.y < 0.03:
            return "beard"
        if size.x < 0.065 and size.z < 0.055 and abs(low.z + high.z - 2 * BROW) < 0.1 and -0.12 < low.y < -0.05 and high.y < -0.04:
            wide = 0.012 < min(abs(low.x), abs(high.x)) < 0.035 or min(abs(low.x), abs(high.x)) < 0.03
            if wide and low.x * high.x > 0:
                return "eyes" if size.z > 0.028 and size.y > 0.028 else "brows"
        if MAN and self.hides_an_arm():
            return "sleeve"
        return ""


    def hides_an_arm(self):
        """Sleeves, the lower shoulder plates and the elbow plates: see `ARMS_FREE` in proportions.py."""
        low, high = self.low, self.high
        if low.x * high.x < 0 or low.z < 1.33 or high.z > 1.6:
            return False
        near, far = sorted((abs(low.x), abs(high.x)))
        many = len(self.faces)
        sleeve = (many > 450 and 0.16 < near < 0.2 and 0.5 < far < 0.56) or (many < 200 and 0.3 < near < 0.33 and 0.39 < far < 0.42 and high.y < 0.15 and low.z > 1.4)
        if SET == "common":  # its shoulders are small already
            return sleeve
        elbow = many > 150 and 0.37 < near < 0.4 and 0.53 < far < 0.56 and high.z < 1.55
        left = low.x > 0 and many > 250 and ((0.19 < near < 0.22 and 0.45 < far < 0.47) or (0.29 < near < 0.32 and 0.49 < far < 0.52))
        right = high.x < 0 and many > 250 and 0.22 < near < 0.24 and 0.38 < far < 0.4
        return sleeve or elbow or left or right


def keep_only(obj, wanted):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in wanted], context="FACES")
    bm.to_mesh(obj.data)
    bm.free()


def painted(name, image):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    texture, glow, out = (nodes.new(k) for k in ("ShaderNodeTexImage", "ShaderNodeEmission", "ShaderNodeOutputMaterial"))
    texture.image = image
    layer = nodes.new("ShaderNodeUVMap")
    layer.uv_map = "Own"
    mat.node_tree.links.new(layer.outputs[0], texture.inputs[0])
    mat.node_tree.links.new(texture.outputs[0], glow.inputs[0])
    mat.node_tree.links.new(glow.outputs[0], out.inputs[0])
    return mat


def image_of(obj):
    return next(n.image for n in obj.data.materials[0].node_tree.nodes if n.type == "TEX_IMAGE" and n.image)


def give_shape(obj):
    proportions.shape(obj, proportions.man if MAN else proportions.woman)


def cut_the_tunic(obj):
    """The tunic ends at the shoulder: strong arms are to be seen."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.faces.ensure_lookup_table()
    for way in (1, -1):
        faces = [f for f in bm.faces if f[bm.faces.layers.int["tunic"]]]
        geom = list({v for f in faces for v in f.verts}) + list({e for f in faces for e in f.edges}) + faces
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(way * proportions.SHOULDER_ENDS, 0, 0), plane_no=(way, 0, 0), clear_outer=True)
    bm.to_mesh(obj.data)
    bm.free()


def main():
    kit.reset()
    rig, armour, glow = bring(OLD)
    model_rig, person, _ = bring(APPROVED)
    old_paint, new_paint = image_of(armour), image_of(person)
    for obj in (armour, person):
        obj.data.uv_layers[0].name = "Own"

    # What is worn, without the old person.
    parts = pieces(armour)
    told = {}
    for part in parts:
        told.setdefault(part.kind(), []).append(part)
    print("OLD", {k: len(v) for k, v in told.items()})
    assert len(told["skin"]) == 1 and len(told["eyes"]) == 2, "the pieces of the old person were not recognised"
    if MAN:
        for part in told[""]:
            size = part.high - part.low
            tasset = 0.7 < part.low.z < 0.82 and 0.94 < part.high.z < 1.02 and max(abs(part.low.x), abs(part.high.x)) > 0.15 and size.x < 0.2 and size.y < 0.25
            if tasset:
                for index in part.verts:
                    spot = armour.data.vertices[index].co
                    spot.x *= HIPS[0]
                    spot.y = 0.015 + (spot.y - 0.015) * HIPS[1]
        tunic = [p for p in told[""] if len(p.faces) > 700 and p.high.z < 1.6 and p.high.x > 0.34 and p.low.x < -0.34 and 1.25 < p.low.z < 1.35]
        assert len(tunic) == 1
        marks = armour.data.attributes.new("tunic", "INT", "FACE")
        for part in tunic:
            for face in part.faces:
                marks.data[face].value = 1
    worn = {f for part in told[""] for f in part.faces}
    keep_only(armour, worn)
    if MAN:
        cut_the_tunic(armour)
        armour.data.attributes.remove(armour.data.attributes["tunic"])
    give_shape(armour)
    if glow:
        give_shape(glow)

    # The person, as approved.
    chosen = {}
    for part in pieces(person):
        chosen.setdefault(part.kind(), []).append(part)
    print("NEW", {k: len(v) for k, v in chosen.items()})
    assert len(chosen["skin"]) == 1 and len(chosen["eyes"]) == 2 and len(chosen["brows"]) >= 2
    kinds = ["skin", "eyes", "brows"] + (["beard"] if MAN and SET != "legendary" else [])
    person.data.materials.clear()
    for name in ("skin", "eyes", "hair"):
        person.data.materials.append(painted(name, new_paint))
    for kind in kinds:
        for part in chosen[kind]:
            for face in part.faces:
                person.data.polygons[face].material_index = {"skin": 0, "eyes": 1}.get(kind, 2)
    keep_only(person, {f for kind in kinds for part in chosen[kind] for f in part.faces})
    armour.data.materials.clear()
    armour.data.materials.append(painted("armour", old_paint))

    for obj in (armour, person):
        obj.parent = None
        obj.modifiers.clear()
    kit.activate(armour, person)
    bpy.ops.object.join()
    whole = bpy.context.object
    bpy.data.objects.remove(model_rig)
    named = os.path.splitext(os.path.basename(OUT))[0]
    whole.name = whole.data.name = NAME
    if glow:
        glow.hide_render = True
    kit.bake_atlas(whole, kit.baked_path(named), samples=4, close_up={"skin": 1.6, "eyes": 3.0})
    for image in bpy.data.images:
        if image.name.endswith("_atlas"):
            image.name = named
    for mat in list(bpy.data.materials):
        if mat.users == 0:
            bpy.data.materials.remove(mat)
    whole.data.materials[0].name = "M_" + NAME
    whole.parent = rig
    whole.modifiers.new("Armature", "ARMATURE").object = rig
    rig.name = "WarriorRig"
    rig.data.name = "WarriorRig"
    print("TRIS", kit.tri_count(whole))
    kit.export([rig, whole] + ([glow] if glow else []), OUT, skinned=True)


main()
