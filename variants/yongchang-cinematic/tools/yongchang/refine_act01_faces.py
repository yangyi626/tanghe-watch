"""Differentiate the first-act cast without changing the shared animation rig.

Run with Blender 4.0: blender -b --python tools/yongchang/refine_act01_faces.py
The first run stores untouched inputs under .local; subsequent runs use those
inputs, so face changes never accumulate. Editable sources and runtime GLBs
are both updated. Original MakeHuman skin attribution remains applicable.
"""
import json
import math
import random
import shutil
from pathlib import Path

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "art-source/yongchang"
OUTPUT = ROOT / "assets/yongchang/models/characters"
BACKUP = ROOT / ".local/cast-face-originals"
ROLES = {
    "YC-C03": ("YC-C03.blend", "emperor", 0.033, (.025, .018, .012)),
    "YC-C04": ("YC-C04-veteran.blend", "veteran", 0.014, (.10, .095, .085)),
    "YC-C01": ("YC-C01.blend", "tanghe", 0.020, (.018, .017, .015)),
    "YC-C05": ("YC-C05.blend", "attendant", 0.0, (.1, .1, .1)),
}


def gaussian(value, centre, radius):
    return np.exp(-((value - centre) / radius) ** 2)


def shape(point, role):
    x, y, z = map(float, point)
    if z < 1.38:
        return (x, y, z)
    front = min(1., max(0., (-y - .055) / .045))
    jaw = math.exp(-((z - 1.445) / .04) ** 2)
    cheek = math.exp(-((z - 1.508) / .023) ** 2)
    nose = math.exp(-((z - 1.505) / .028) ** 2 - (x / .021) ** 2) * front
    if role == "emperor":
        # Long lower face, high cheekbones, strong bridge and a heavy brow.
        x *= 1 - .15 * jaw + .05 * cheek
        y -= .005 * nose
        y += .004 * cheek * math.exp(-((abs(x) - .046) / .019) ** 2) * front
        z -= .010 * jaw * front
    elif role == "veteran":
        # Narrow jaw, hollow cheeks and an old, slightly uneven nose.
        x *= 1 - .15 * jaw - .065 * cheek
        y += .009 * cheek * math.exp(-((abs(x) - .043) / .022) ** 2) * front
        x += .0027 * nose
        z -= .004 * jaw * front
    elif role == "tanghe":
        # Broad chin and a square, fuller lower face.
        x *= 1 + .12 * jaw + .035 * cheek
        y -= .005 * jaw * front
        z += .003 * jaw * front
    else:
        x *= 1 + .11 * cheek - .055 * jaw
        y -= .005 * cheek * front
        z += .005 * jaw * front
    return (x, y, z)


def skin_atlas(body, role, destination):
    mat = body.data.materials[0]
    tex = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE")
    # Packed Blender images keep the exact original atlas, including its UVs.
    original = tex.image
    width, height = original.size
    rgba = np.empty(width * height * 4, dtype=np.float32)
    original.pixels.foreach_get(rgba)
    pixels = rgba.reshape(height, width, 4).copy()
    body.data.calc_loop_triangles()
    uv = body.data.uv_layers.active.data
    positions = np.zeros((height, width, 3), dtype=np.float32)
    mask = np.zeros((height, width), dtype=bool)
    # Rasterise rest-space facial positions into the original atlas.
    for tri in body.data.loop_triangles:
        points = np.array([body.data.vertices[v].co[:] for v in tri.vertices])
        if points[:, 2].min() < 1.395 or points[:, 1].min() > -.07:
            continue
        uvs = np.array([uv[l].uv[:] for l in tri.loops]) * [width - 1, height - 1]
        lo = np.maximum(np.floor(uvs.min(axis=0)).astype(int), 0)
        hi = np.minimum(np.ceil(uvs.max(axis=0)).astype(int), [width - 1, height - 1])
        xx, yy = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        a, b, c = uvs
        denom = (b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(denom) < 1.e-6:
            continue
        s = ((b[1]-c[1])*(xx-c[0])+(c[0]-b[0])*(yy-c[1]))/denom
        t = ((c[1]-a[1])*(xx-c[0])+(a[0]-c[0])*(yy-c[1]))/denom
        ok = (s >= -.001) & (t >= -.001) & (s+t <= 1.001)
        target = positions[lo[1]:hi[1]+1, lo[0]:hi[0]+1]
        target[ok] = (s[...,None]*points[0]+t[...,None]*points[1]+(1-s-t)[...,None]*points[2])[ok]
        mask[lo[1]:hi[1]+1, lo[0]:hi[0]+1] |= ok
    x, y, z = positions.transpose(2,0,1)
    front = np.clip((-y-.075)/.025,0,1)*mask
    age = {"emperor": .80, "veteran": 1., "tanghe": .62, "attendant": .25}[role]
    crease = np.zeros_like(x)
    # Soft, irregular folds follow anatomy instead of stripes on the UV atlas.
    for level in (1.565, 1.574):
        curve = level + .004*(x/.065)**2 + .0008*np.sin(x*180)
        crease += .15*gaussian(z,curve,.00065)*gaussian(x,0,.062)
    for side in (-1,1):
        sx = x*side
        crease += .20*gaussian(x,side*.010,.0014)*gaussian(z,1.557,.013)
        for level in (1.527,1.522):
            curve = level+.010*((sx-.032)/.029)**2
            crease += .16*gaussian(z,curve,.00085)*gaussian(sx,.034,.023)
        for slope in (-.32,.08,.38):
            curve = 1.542+slope*(sx-.054)
            crease += .16*gaussian(z,curve,.0008)*gaussian(sx,.060,.011)
        fold = .021+.40*(1.499-z)
        crease += .20*gaussian(sx,fold,.0015)*gaussian(z,1.481,.021)
    # The old soldier's weathering is warmer and patchier than the court faces.
    shade = (1 - age*crease*front)[...,None]
    pixels[:,:,:3] *= shade
    rng = np.random.default_rng(41)
    grain = rng.normal(0,.007,pixels.shape[:2])*front
    pixels[:,:,:3] += grain[...,None]
    if role == "veteran":
        pixels[:,:,:3] *= 1-(.045*front)[...,None]
        pixels[:,:,:3] += front[...,None]*np.array([.006,-.007,-.012])
    elif role == "attendant":
        # Use the clean-shaven original for this character, not the shared beard.
        pixels[:,:,:3] += front[...,None]*np.array([.015,.013,.009])
    pixels = np.clip(pixels,0,1)
    out = bpy.data.images.new("Distinct face - "+role,width=width,height=height,alpha=True)
    out.pixels.foreach_set(pixels.ravel())
    out.filepath_raw = str(destination/"Face.png")
    out.file_format = "PNG"
    out.save()
    out.pack()
    tex.image=out
    bsdf=next(n for n in mat.node_tree.nodes if n.type=="BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value=.77 if role=="veteran" else .68
    bsdf.inputs["Specular IOR Level"].default_value=.28


def beard(body, rig, role, length, color):
    if not length:
        return
    rng=random.Random(73)
    verts=[]; faces=[]
    body.data.calc_loop_triangles()
    for tri in body.data.loop_triangles:
        points=[body.data.vertices[i].co.copy() for i in tri.vertices]
        centre=sum(points,points[0]*0)/3
        x,y,z=centre
        moustache=1.474 < z < 1.494 and .006 < abs(x) < .031
        chin=1.406 < z < 1.455 and abs(x)<.052
        if y>-.095 or not (moustache or chin):
            continue
        area=tri.area
        count=min(9,int(area*230000)+1)
        for _ in range(count):
            u,v=rng.random(),rng.random()
            if u+v>1: u,v=1-u,1-v
            p=points[0]*u+points[1]*v+points[2]*(1-u-v)
            normal=tri.normal
            p+=normal*.0009
            strand=length*rng.uniform(.5,1.)*(.45 if moustache else 1.)
            end=p.copy()
            end.z-=strand
            end.y-=strand*.26
            end.x+=rng.uniform(-.003,.003)+(math.copysign(.003,p.x) if moustache else 0.)
            width=rng.uniform(.00005,.00012)
            k=len(verts)
            verts.extend([p+type(p)((-width,0,0)),p+type(p)((width,0,0)),end])
            faces.append((k,k+1,k+2))
    mesh=bpy.data.meshes.new("Short facial hair - "+role)
    mesh.from_pydata(verts,[],faces); mesh.update()
    obj=bpy.data.objects.new(mesh.name,mesh); bpy.context.collection.objects.link(obj)
    mat=bpy.data.materials.new("Salt and pepper facial hair - "+role);mat.use_nodes=True
    bsdf=mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value=(*color,1)
    bsdf.inputs["Roughness"].default_value=.90
    obj.data.materials.append(mat)
    grey=mat.copy();grey.name="Grey strands - "+role
    grey.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value=(*(c*1.8 for c in color),1)
    obj.data.materials.append(grey)
    for face in obj.data.polygons:
        face.material_index = int(rng.random() < (.55 if role=="veteran" else .18))
    obj.parent=rig
    group=obj.vertex_groups.new(name="jaw")
    group.add(range(len(verts)),1.,"REPLACE")
    obj.modifiers.new("Follow jaw","ARMATURE").object=rig
    return len(faces)


def build(code, spec):
    filename, role, length, color=spec
    source=SOURCE/code/filename
    backup=BACKUP/code/filename
    if not backup.exists():
        backup.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(source,backup)
    bpy.ops.wm.open_mainfile(filepath=str(backup))
    body=bpy.data.objects["Weathered face, neck and hands"]
    rig=next(o for o in bpy.data.objects if o.type=="ARMATURE")
    rig.animation_data.action=None
    for track in rig.animation_data.nla_tracks: track.mute=False
    bpy.context.scene.frame_set(1)
    textures=source.parent/"textures";textures.mkdir(exist_ok=True)
    if role=="attendant":
        mat=body.data.materials[0]
        tex=next(n for n in mat.node_tree.nodes if n.type=="TEX_IMAGE")
        tex.image=bpy.data.images.load(str(SOURCE/"YC-C04/textures/Skin.jpg"),check_existing=False)
    # Bake age on the original UV coordinates before applying face-specific form.
    skin_atlas(body,role,textures)
    for name in (body.name,"Paired brown eyes","Eyebrows"):
        obj=bpy.data.objects.get(name)
        if obj:
            for v in obj.data.vertices: v.co=shape(v.co,role)
    hair_count=beard(body,rig,role,length,color)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in bpy.context.scene.objects: obj.select_set(obj.type=="MESH")
    bpy.context.view_layer.objects.active=body
    bpy.ops.object.join()
    body.name=code
    out="YC-C04-veteran" if code=="YC-C04" else code
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT/(out+".glb")),export_format="GLB",
        export_colors=True,export_animation_mode="NLA_TRACKS",export_all_influences=False,
        export_optimize_animation_size=True)
    return {"role":role,"hair_triangles":hair_count,"source":str(source.relative_to(ROOT)),
            "runtime":str((OUTPUT/(out+".glb")).relative_to(ROOT)),
            "animations":[t.name for t in rig.animation_data.nla_tracks]}


if __name__=="__main__":
    BACKUP.mkdir(parents=True,exist_ok=True)
    reports=[build(code,spec) for code,spec in ROLES.items()]
    (ROOT/".local/face-refinement.json").write_text(json.dumps(reports,indent=2))
