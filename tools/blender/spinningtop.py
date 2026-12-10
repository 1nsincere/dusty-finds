"""SpinningTop: four lathed colour groups, built with the existing item helpers.

Owner: Dwayne (Dev 2). Run headless with Blender; no Studio or shared-code changes.
Outputs go to ignored assets/models and assets/previews, not into the game.
Default rebuilds the final pass; append -- --iteration 1 to reproduce the initial pass.
"""

import json
import os
import sys
import argparse

sys.dont_write_bytecode = True  # Do not rewrite the shared helper's tracked bytecode.
sys.path.insert(0, os.path.dirname(__file__))

import bpy
import bmesh
from mathutils import Vector
from common import OUT_MODELS, OUT_PREVIEWS, export_glb, finish, lathe, metal_material, preview_cycles, reset_scene, triangle_count


def build(iteration):
    reset_scene()
    os.makedirs(OUT_MODELS, exist_ok=True)
    os.makedirs(OUT_PREVIEWS, exist_ok=True)

    body = lathe("Body", [
        (0, 0.16), (0.12, 0.16), (0.25, 0.24), (0.48, 0.40),
        (0.70, 0.60), (0.87, 0.78), (0.90, 0.86), (0.87, 0.91),
        (0.70, 0.94), (0.28, 0.96), (0, 0.96),
    ], steps=32)
    finish(body, "Body", "terracotta", subsurf=1)

    cap_profile = [
        (0, 0.94), (0.80, 0.94), (0.88, 0.96), (0.88, 1.00),
        (0.78, 1.04), (0.30, 1.06), (0, 1.06),
    ] if iteration == 1 else [
        # Seat the cap into the shoulder instead of leaving the first pass's dark gap.
        # The shallow concentric bead is part of Cap, not extra trim objects.
        (0, 0.92), (0.80, 0.92), (0.85, 0.91), (0.86, 0.93),
        (0.855, 0.96), (0.82, 0.975), (0.73, 0.985), (0.715, 1.006),
        (0.69, 1.006), (0.675, 0.987), (0.35, 0.994), (0.16, 1.01), (0, 1.01),
    ]
    cap = lathe("Cap", cap_profile, steps=32 if iteration == 1 else 40)
    finish(cap, "Cap", "cream", subsurf=0)

    stem_profile = [
        (0, 1.02), (0.14, 1.02), (0.14, 1.09), (0.10, 1.13),
        (0.09, 1.48), (0.12, 1.53), (0.12, 1.58), (0.08, 1.61), (0, 1.61),
    ] if iteration == 1 else [
        # A shorter tapered grip with rounded collar/finial profiles, readable at shelf scale.
        (0, 1.00), (0.14, 1.00), (0.15, 1.015), (0.15, 1.035),
        (0.135, 1.06), (0.10, 1.09), (0.085, 1.35), (0.10, 1.385),
        (0.13, 1.41), (0.14, 1.435), (0.135, 1.46), (0.11, 1.48),
        (0.06, 1.49), (0, 1.49),
    ]
    stem = lathe("Stem", stem_profile, steps=32 if iteration == 1 else 40)
    finish(stem, "Stem", "oak", subsurf=0)

    tip = lathe("Tip", [
        (0, 0), (0.025, 0.012), (0.05, 0.06), (0.085, 0.14),
        (0.12, 0.20), (0, 0.20),
    ], steps=24)
    finish(tip, "Tip", "grey", subsurf=0)
    metal_material(tip, "grey", 0.8, 0.28)

    parts = [body, cap, stem, tip]
    assert [part.name for part in parts] == ["Body", "Cap", "Stem", "Tip"]
    counts = {part.name: triangle_count([part]) for part in parts}
    total = triangle_count(parts)
    print("TRIANGLES", total, flush=True)
    print("PART_TRIANGLES", json.dumps(counts), flush=True)
    assert total <= 5000, "Reduce geometry before exporting"
    assert all(count <= 20000 for count in counts.values())

    mesh_checks = {}
    for part in parts:
        bm = bmesh.new()
        bm.from_mesh(part.data)
        mesh_checks[part.name] = {
            "non_manifold_edges": sum(not edge.is_manifold for edge in bm.edges),
            "volume": bm.calc_volume(signed=True),
        }
        bm.free()
        assert mesh_checks[part.name]["non_manifold_edges"] == 0, part.name + " has an open mesh"
        assert mesh_checks[part.name]["volume"] > 0, part.name + " has invalid orientation/volume"
    vertices = [part.matrix_world @ vertex.co for part in parts for vertex in part.data.vertices]
    dimensions = [max(v[axis] for v in vertices) - min(v[axis] for v in vertices) for axis in range(3)]
    assert 1.6 <= dimensions[0] <= 2.2 and 1.6 <= dimensions[1] <= 2.2

    if iteration == 2:
        # Painted toy finish, not kettle metal: retain diffuse colour while giving the edges a soft highlight.
        for part, roughness in [(body, 0.34), (cap, 0.38), (stem, 0.42)]:
            part.data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = roughness
    stem_path = "SpinningTop_v1" if iteration == 1 else "SpinningTop"
    preview_cycles(os.path.join(OUT_PREVIEWS, stem_path + ".png"), distance=3.4, height=2.5, look_z=0.80, samples=32)
    camera = bpy.context.scene.camera
    camera.location = (3.4, -0.3, 1.65)
    camera.rotation_euler = (Vector((0, 0, 0.80)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.render.filepath = os.path.join(OUT_PREVIEWS, stem_path + "_side.png")
    bpy.ops.render.render(write_still=True)
    export_glb(os.path.join(OUT_MODELS, stem_path + ".glb"), parts)
    with open(os.path.join(OUT_MODELS, stem_path + "_verification.json"), "w", encoding="utf-8") as handle:
        json.dump({"iteration": iteration, "triangles": total, "part_triangles": counts,
                   "dimensions_blender_xyz": dimensions, "mesh_checks": mesh_checks}, handle, indent=2)
    print("DONE", stem_path, flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--iteration", type=int, choices=(1, 2), default=2)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    build(args.iteration)
