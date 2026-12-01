"""Run in Blender 4.0 with the supplied .blend open. Pass the output GLB after --."""

import sys
from pathlib import Path

import bpy


def export(destination):
    rig = bpy.data.objects["VeteranRig"]
    rig.animation_data.action = None
    for track in rig.animation_data.nla_tracks:
        track.mute = False

    # Merge for the runtime mesh only. The editable .blend keeps tailoring parts.
    bpy.ops.object.select_all(action="DESELECT")
    body = bpy.data.objects["Weathered face, neck and hands"]
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            obj.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.name = "Veteran"
    if body.data.color_attributes.get("Tint"):
        body.data.color_attributes.render_color_index = body.data.color_attributes.find("Tint")
    bpy.ops.export_scene.gltf(
        filepath=str(destination),
        export_format="GLB",
        export_colors=True,
        export_animation_mode="NLA_TRACKS",
        export_all_influences=False,
        export_optimize_animation_size=True,
    )


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if len(args) != 1 or Path(args[0]).suffix.lower() != ".glb":
        raise SystemExit("Pass an output .glb path after --")
    export(Path(args[0]).resolve())
