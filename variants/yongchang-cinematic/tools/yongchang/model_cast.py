"""Tailor the Yongchang cast on the editable C04 rig. Run in Blender 4.0."""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Quaternion, Vector
from PIL import Image, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parent))
import model_workshop as w

# Body dye, facing, jaw width and nose projection in rest-space metres.
CAST = {
    1: ("#294757", "#ae8860", 1.04, .009),
    2: ("#294757", "#ae8860", 1.04, .009),
    3: ("#bd8642", "#704329", 1.13, .017),
    5: ("#763e43", "#37464b", .90, -.004),
    6: ("#696e5b", "#a08c70", 1.07, .002),
    7: ("#547779", "#784a44", .84, -.007),
    8: ("#40515a", "#89473c", 1.12, .007),
    9: ("#746659", "#6d4840", 1.07, .002),
    10: ("#4a4840", "#503b32", .95, .001),
    11: ("#a9a498", "#747e79", 1.04, .009),
    12: ("#676052", "#59635c", .97, .006),
}
BASE = w.SOURCE / "YC-C04"
FLAT = ("Knotted", "Bias ", "Knot", "Headcloth")
PACK = ("Gathered", "Bundle", "Woven carrying")


def bind(obj, rig, bone):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.parent = rig
    group = obj.vertex_groups.new(name=bone)
    group.add(range(len(obj.data.vertices)), 1.0, "REPLACE")
    obj.modifiers.new("Follow body", "ARMATURE").object = rig
    return obj


def headwear(i, rig):
    cloth = w.surface("Woven black gauze", (.022,.026,.029), .78)
    edging = w.surface("Silk binding", (.080,.070,.057), .51)
    gold = w.surface("Gilt fittings", (.46,.29,.095), .38, .7)
    def crown(name, x, y, z, profile, mat, ratio=1.15):
        return bind(w.lathe(name,(x,y,z),profile,mat,48,ratio),rig,"head")
    # Follow the cut of the scalp mesh: high at the brow, low at the nape.
    brim = []
    for lift,radius in ((0,.094),(.005,.095),(.046,.093),(.063,.088)):
        edge=[]
        for j in range(64):
            a=math.tau*j/64
            edge.append((radius*math.cos(a),-.030+radius*1.29*math.sin(a),
                         1.552-.029*math.sin(a)+lift))
        brim.append(edge)
    bind(w.rings("Shaped cap band",brim,cloth),rig,"head")
    if i in (1,2,3,5):
        height = .135 if i == 3 else .094
        crown("Folded gauze crown",0,-.024,1.594,[(0,.090),(.035,.092),(height*.8,.077),(height,.047),(height+.004,.015)],cloth,1.23)
        for side in (-1,1):
            length = .145 if i == 1 else .095
            points = [(side*.064,.032,1.584),(side*(.085+length*.54),.050,1.601),
                      (side*(.087+length),.070,1.617 if i!=3 else 1.708)]
            if i == 3:
                points=[(side*.064,.048,1.585),(side*.077,.091,1.628),(side*.048,.071,1.698)]
            rows=[[(x,y-.004,z-h),(x,y+.004,z-h),(x,y+.004,z+h),(x,y-.004,z+h)]
                  for (x,y,z),h in zip(points,(.013,.017,.008))]
            bind(w.rings("Wing of gauze cap",rows,cloth,False),rig,"head")
        bind(w.tube("Brow seam",brim[1]+brim[1][:1],.0016,edging),rig,"head")
    elif i in (8,10):
        crown("Forged helmet",0,-.023,1.546,[(0,.113),(.012,.115),(.022,.096),(.085,.086),(.13,.052),(.153,.012)],edging)
        crown("Finial",0,-.023,1.696,[(0,.017),(.013,.019),(.03,.006)],gold)
    else:
        crown("Bound hair",0,-.023,1.556,[(0,.091),(.047,.092),(.092,.065),(.114,.014)],cloth)
        crown("Coiled bun",0,.045,1.638,[(0,.030),(.018,.047),(.054,.042),(.068,.014)],cloth,.85)
        if i == 7:
            bind(w.tube("Hairpin",[(-.068,.06,1.652),(.070,.032,1.687)],.004,gold),rig,"head")
    if i in (1,3,5,8):
        for j in range(11):
            theta=math.pi*(j-5)/12
            x=.172*math.sin(theta)
            y=-.161*math.cos(theta)-.011
            plate=w.block("Belt plaque",(x,y,.976),(.047,.009,.041),gold,.004)
            plate.rotation_euler.z=theta
            bind(plate,rig,"spine05")


def recolor(i, dest):
    atlas = Image.open(BASE/"textures/Travel-cloth.jpg").convert("RGB")
    body,trim,*_=CAST[i]
    for index,color in [(0,body),(1,trim),(2,"#c0b49c")]:
        x=index%2*1024
        y=index//2*682
        box=(x,y,x+1024,y+682)
        gray=ImageOps.autocontrast(ImageOps.grayscale(atlas.crop(box)),cutoff=.3)
        atlas.paste(ImageOps.colorize(gray,"#16191b",color,midpoint=135),box)
    path=dest/"Court-cloth.jpg"
    atlas.save(path,quality=91)
    for node in bpy.data.materials["TravelCloth"].node_tree.nodes:
        if node.type=="TEX_IMAGE" and node.image.name.startswith("Travel-cloth"):
            node.image=bpy.data.images.load(str(path))
    if i in (2,5,6,7,8,9,10):
        node=next(n for n in bpy.data.materials["Skin"].node_tree.nodes if n.type=="TEX_IMAGE")
        node.image=bpy.data.images.load(str(BASE/"textures/Skin.jpg"),check_existing=True)


def trim_arms(obj):
    bm=bmesh.new()
    bm.from_mesh(obj.data)
    deform=bm.verts.layers.deform.active
    remove=[]
    for v in bm.verts:
        weights=v[deform]
        dominant=max(weights.items(),key=lambda item:item[1],default=None)
        name=obj.vertex_groups[dominant[0]].name if dominant else ""
        if not name.startswith(("upperarm","lowerarm","wrist","finger","metacarpal")):
            remove.append(v)
    bmesh.ops.delete(bm,geom=remove,context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()


def costume(i,rig):
    linen=w.surface("Undyed hemp",(.27,.224,.168),.91)
    blue=w.surface("Indigo apron",(.054,.103,.114),.9)
    leather=w.surface("Oiled hide",(.105,.061,.040),.67)
    iron=w.surface("Dark iron",(.102,.114,.12),.54,.67)
    if i in (6,7,11):
        half_width = .215 if i==7 else .19
        hem=.39 if i==7 else (.52 if i==11 else .64)
        rows=[]
        for z,span,depth in ((hem,half_width,.164),(hem+.026,half_width,.164),
                             (.79,half_width*.95,.157),(.965,.17,.151)):
            rows.append([(span*math.sin(a),-.028-depth*math.cos(a)-.005*math.cos(10*a),z)
                         for a in [j*math.pi/24 for j in range(-17,18)]])
        verts=[p for row in rows for p in row]
        n=len(rows[0])
        faces=[(k,k+1,k+n+1,k+n) for k in range(len(verts)-n) if k%n!=n-1]
        obj=w.mesh("Pleated overskirt" if i==7 else "Split work apron",verts,faces,blue if i!=11 else linen,True)
        obj.modifiers.new("Turned edge","SOLIDIFY").thickness=.004
        bind(obj,rig,"spine05")
    if i==8:
        for layer in range(5):
            for j in range(-6,7):
                a=j*.20
                x=(.172+.014*layer)*math.sin(a)
                y=-.018-(.163-.003*layer)*math.cos(a)
                plate=w.block("Laced breast plate",(x,y,1.001+.053*layer),(.047,.014,.068),iron,.005)
                plate.rotation_euler.z=a
                bind(plate,rig,"spine02" if layer>2 else "spine04")
    if i in (9,12):
        side="L" if i==9 else "R"
        bone=rig.data.bones["lowerarm01."+side]
        for j in range(6):
            p=bone.head_local.lerp(bone.tail_local,.3+j*.09)
            obj=w.lathe("Overlapping linen binding",p,[(-.014,.052),(.005,.055),(.015,.052)],linen if i==9 else leather,24)
            obj.rotation_euler=(bone.tail_local-bone.head_local).to_track_quat("Z","Y").to_euler()
            # The cylinder vertices are in object space.
            for v in obj.data.vertices:
                v.co-=p
            obj.location=p
            bind(obj,rig,bone.name)


def gesture(rig,name,source,target,side,closed,lean=0):
    """Aim the wrist by rotating both arm segments in armature space."""
    scene=bpy.context.scene
    ad=rig.animation_data
    action=bpy.data.actions[source].copy()
    action.name=name
    ad.action=action
    hand=rig.pose.bones["wrist."+side]
    for f,t in [(1,0),(12,.25),(25,1),(37,1),(50,0)]:
        scene.frame_set(f)
        if lean:
            spine=rig.pose.bones["spine01"]
            pose=spine.matrix.copy()
            pose=Quaternion((1,0,0),math.radians(lean*t)).to_matrix().to_4x4() @ pose
            pose.translation=spine.head
            spine.matrix=pose
            spine.keyframe_insert(data_path="rotation_quaternion",frame=f)
            bpy.context.view_layer.update()
        goal=hand.head.lerp(Vector(target),t)
        for _ in range(9):
            for joint in ["lowerarm01.","upperarm01."]:
                bone=rig.pose.bones[joint+side]
                a=hand.head-bone.head
                b=goal-bone.head
                if a.length<.001 or b.length<.001:
                    continue
                pose=bone.matrix.copy()
                rotation=a.rotation_difference(b)
                pose=rotation.to_matrix().to_4x4()@pose
                pose.translation=bone.head
                bone.matrix=pose
                bpy.context.view_layer.update()
        for joint in ["lowerarm01.","upperarm01."]:
            rig.pose.bones[joint+side].keyframe_insert(data_path="rotation_quaternion",frame=f)
        for finger in range(2,6):
            for segment in range(1,4):
                bone=rig.pose.bones[f"finger{finger}-{segment}.{side}"]
                bone.rotation_quaternion=Quaternion((1,0,0),closed*t*(.48 if segment==1 else .68))
                bone.keyframe_insert(data_path="rotation_quaternion",frame=f)
    ad.action=None
    track=ad.nla_tracks.new()
    track.name=name
    track.strips.new(name,1,action)
    track.mute=True


def build(i, variant=False):
    bpy.ops.wm.open_mainfile(filepath=str(BASE/"YC-C04-veteran.blend"))
    code=f"YC-C{i:02}"+("-work" if variant else "")
    dest=w.SOURCE/code
    dest.mkdir(exist_ok=True)
    rig=bpy.data.objects["VeteranRig"]
    rig.name=code+" Rig"
    body=bpy.data.objects["Weathered face, neck and hands"]
    for obj in list(bpy.context.scene.objects):
        if obj.type!="MESH":
            continue
        if obj.name.startswith(PACK) and i!=12 or obj.name.startswith(FLAT) and i!=12:
            bpy.data.objects.remove(obj,do_unlink=True)
        elif i==2:
            if obj in (body,) or obj.name.startswith(("Faced cuff","Cross-collar")):
                trim_arms(obj)
            else:
                bpy.data.objects.remove(obj,do_unlink=True)
        elif obj==body or obj.name in ("Paired brown eyes","Eyebrows"):
            for v in obj.data.vertices:
                x,y,z=v.co
                if z<1.39:
                    continue
                jaw=math.exp(-((z-1.464)/.052)**2)
                nose=math.exp(-((z-1.503)/.027)**2-(x/.025)**2)
                v.co.x=x*(1+(CAST[i][2]-1)*jaw)
                v.co.y=y-CAST[i][3]*nose*min(1,max(0,(-y-.07)/.04))
    if i==7:
        for obj in bpy.context.scene.objects:
            if obj.type!="MESH":
                continue
            for v in obj.data.vertices:
                x,y,z=v.co
                shoulder=math.exp(-((z-1.32)/.14)**2)
                waist=math.exp(-((z-.97)/.10)**2)
                v.co.x *= 1-.11*shoulder-.055*waist
                if abs(x)<.18 and y<0:
                    v.co.y -= .024*math.exp(-((z-1.19)/.085)**2)
    if variant:
        CAST[i]=(("#8c614d" if i==6 else "#536489"),"#b5a17c",*CAST[i][2:])
    recolor(i,dest)
    if i not in (2,12):
        headwear(i,rig)
    costume(i,rig)
    if variant:
        for obj in bpy.context.scene.objects:
            if obj.name.startswith(("Split work apron","Pleated overskirt")):
                for v in obj.data.vertices:
                    v.co.z+=max(0,.90-v.co.z)*.29
    ad=rig.animation_data
    for track in list(ad.nla_tracks):
        if track.name=="Tighten" and i!=12:
            ad.nla_tracks.remove(track)
        else:
            track.mute=True
    if i==3:
        # Lift the seated eye line to the visitor across the table.
        curve=bpy.data.actions["Sit"].fcurves.find('pose.bones["neck02"].rotation_quaternion',index=1)
        for key in curve.keyframe_points:
            key.co.y-=.104
            key.handle_left.y-=.104
            key.handle_right.y-=.104
        curve.update()
    if i in (1,2,3):
        seated=i==3
        gesture(rig,"Receive" if seated else "Present","Sit" if seated else "Wait",
                (-.08,-.46,.96 if seated else 1.07),"R",1)
        if i!=3:
            gesture(rig,"PickUp","Wait",(-.13,-.40,.90),"R",1)
        else:
            # Blend facial dialogue curves onto the chair pose.
            speak=bpy.data.actions["Sit"].copy()
            speak.name="SpeakSeated"
            for fc in bpy.data.actions["Speak"].fcurves:
                if not any(s in fc.data_path for s in ("jaw","oris","oculi","orbicularis","levator")):
                    continue
                old=speak.fcurves.find(fc.data_path,index=fc.array_index)
                if old:
                    speak.fcurves.remove(old)
                curve=speak.fcurves.new(fc.data_path,index=fc.array_index)
                for k in fc.keyframe_points:
                    curve.keyframe_points.insert(k.co.x,k.co.y)
            t=ad.nla_tracks.new()
            t.name=speak.name
            t.strips.new(speak.name,1,speak)
    if i in (6,7,8,9,11,12):
        name,base,target={
            6:("BraceBeam","Wait",(-.22,-.39,1.28)),
            7:("Weave","Sit",(-.08,-.34,.84)),
            8:("Signal","Wait",(-.26,-.31,1.47)),
            9:("CradleArm","Wait",(.06,-.27,1.1)),
            11:("RestHand","Sit",(-.1,-.30,.71)),
            12:("GatherPack","Sit",(-.15,-.31,.85)),
        }[i]
        gesture(rig,name,base,target,"R",.67)
    if not variant and i in (6,7,8,9):
        name,target,lean={
            6:("TakeHand",(-.13,-.44,1.08),8),
            7:("ReachBelow",(-.15,-.43,.86),36),
            8:("BraceDoor",(-.25,-.21,1.40),15),
            9:("ReachAbove",(-.13,-.31,1.53),-8),
        }[i]
        gesture(rig,name,"Wait",target,"R",.52,lean)
    ad.action=None
    for t in ad.nla_tracks:
        t.mute=False
    bpy.context.scene.frame_set(1)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(dest/(code+".blend")),compress=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in bpy.context.scene.objects:
        obj.select_set(obj.type=="MESH")
    bpy.context.view_layer.objects.active=body
    bpy.ops.object.join()
    body.name=code
    bpy.ops.export_scene.gltf(filepath=str(w.MODELS/"characters"/(code+".glb")),
                              export_animation_mode="NLA_TRACKS",export_all_influences=False)


if __name__=="__main__":
    for spec in (sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else map(str,CAST)):
        build(int(spec.split("-")[0]),spec.endswith("-work"))
