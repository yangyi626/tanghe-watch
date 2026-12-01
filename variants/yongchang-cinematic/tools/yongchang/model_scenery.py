"""Make the modular scenery and small objects in Blender, in metres."""
import math
import json
import os
import random
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))
import model_workshop as w
from model_surfaces import LIB, PALETTES

TAU=math.tau
PI=math.pi
WOOD="T02-beam"
RED="T01-lacquer"
WOOD2="T01-cypress"
STONE="T02-rubble"
TRIM="T02-granite"
SLATE="T02-slate"
LIME="T02-lime"
TILE="T01-tile"
GOLD="T01-bronze"
HEMP="T04-hemp"
CORD="T04-cord"
BLUE="T04-indigo"
HIDE="T04-hide"


def mat(key):
    existing=bpy.data.materials.get(key)
    if existing:
        return existing
    rgb,_,rough,metal=PALETTES[key]
    m=w.surface(key,tuple((v/255)**2.2 for v in rgb),rough,metal)
    tree=m.node_tree
    shader=tree.nodes.get("Principled BSDF")
    for suffix,socket in (("color","Base Color"),("normal","Normal"),("rough","Roughness")):
        tex=tree.nodes.new("ShaderNodeTexImage")
        tex.image=bpy.data.images.load(str(LIB/(key+"-"+suffix+".jpg")),check_existing=True)
        output=tex.outputs["Color"]
        if suffix!="color":
            tex.image.colorspace_settings.name="Non-Color"
        if suffix=="normal":
            normal=tree.nodes.new("ShaderNodeNormalMap")
            normal.inputs["Strength"].default_value=.45
            tree.links.new(output,normal.inputs["Color"])
            output=normal.outputs[0]
        tree.links.new(output,shader.inputs[socket])
    return m


def block(name,p,d,key,edge=.009):
    return w.block(name,p,d,mat(key),edge)


def beam(name,a,b,side,depth,key=WOOD):
    return w.rail(name,a,b,side,depth,mat(key))


def turned(name,p,profile,key,n=28,ratio=1):
    return w.lathe(name,p,profile,mat(key),n,ratio)


def cord(name,pts,r,key=CORD,n=8):
    return w.tube(name,pts,r,mat(key),n)


def parent_parts(objects,name,p):
    root=bpy.data.objects.new(name,None)
    bpy.context.collection.objects.link(root)
    root.location=p
    bpy.context.view_layer.update()
    for ob in objects:
        inverse=root.matrix_world.inverted()
        ob.parent=root
        ob.matrix_parent_inverse=inverse
    return root


def panel(cx,z0,width,height,key=WOOD2,y=0):
    for s in [-1,1]:
        block("Frame upright",(cx+s*(width/2-.033),y,z0+height/2),(.066,.096,height),key)
    for z in (z0+.045,z0+height-.045):
        block("Mortised rail",(cx,y,z),(width-.08,.095,.09),key)
    for i in range(1,8):
        block("Lattice mullion",(cx-width/2+i*width/8,y,z0+height/2),(.018,.034,height-.12),key,.002)
    for frac in (.17,.23,.50,.77,.83):
        block("Lattice rail",(cx,y+.01,z0+height*frac),(width-.1,.032,.021),key,.002)


def footing(x,y,h=3.62,key=RED):
    turned("Dressed column base",(x,y,0),[(0,.34),(.085,.34),(.11,.31),(.15,.26),(.20,.25),(.25,.19)],TRIM,32)
    turned("Tapered column",(x,y,.21),[(0,.195),(.17,.20),(h-.38,.174),(h-.21,.177)],key,32)
    for z,width in [(h-.23,.5),(h-.13,.62),(h-.04,.76)]:
        block("Capital block",(x,y,z),(width,.48,.105),key)


def masonry(width,height,y=0,depth=.48,key=STONE,cx=0):
    rows=max(1,round(height/.36))
    dy=height/rows
    block("Bedding mortar",(cx,y+.024,height/2),(width-.025,depth-.07,height-.022),LIME)
    for j in range(rows):
        lo=-width/2
        while lo<width/2-.01:
            span=min(width/2-lo,rng.uniform(.56,1.04)*(.57 if lo==-width/2 and j%2 else 1))
            block("Face stone",(cx+lo+span/2,y+rng.uniform(-.013,.013),(j+.5)*dy),
                  (max(.006,span-.012),depth,dy-.014),key,.017)
            lo+=span


def tile_roof(width,depth,eave,rise,key=TILE):
    # Barrel courses follow the change in roof pitch from eave to ridge.
    def height(t):
        return eave+rise*(.59*t+.41*t*t)
    for s in [-1,1]:
        rows=[]
        for k in range(9):
            t=k/8
            rows.append([(-width/2,s*depth*.5*(1-t),height(t)),(width/2,s*depth*.5*(1-t),height(t))])
        verts=[v for row in rows for v in row]
        faces=[(i,i+1,i+3,i+2) for i in range(0,16,2)]
        if s==1:
            faces=[tuple(reversed(f)) for f in faces]
        obj=w.mesh("Tile bed",verts,faces,mat(key))
        obj.modifiers.new("Eave thickness","SOLIDIFY").thickness=.075
        count=max(4,round(width/.22))
        for j in range(count):
            x=width*((j+.5)/count-.5)
            pts=[(x,s*depth*.5*(1-k/8),height(k/8)+.026) for k in range(9)]
            cord("Raised barrel course",pts,.054,key,9)
            turned("Circular tile end",(0,0,0),[(0,.063),(.043,.068),(.055,.059)],key,16).matrix_world = tile_end(x,s,depth,eave)
    cord("Ridge cap",[(-width*.52,0,eave+rise+.08),(width*.52,0,eave+rise+.08)],.106,key,16)


def tile_end(x,s,depth,eave):
    from mathutils import Matrix
    return Matrix.Translation((x,s*depth/2,eave+.026)) @ Matrix.Rotation(-s*PI/2,4,"X")


def gate(palace):
    width=6.5 if palace else 4.0
    h=4.2 if palace else 2.9
    for side in (-1,1):
        x=side*(width/2+.16)
        block("Gate jamb",(x,0,h/2),(.32,.65,h),RED if palace else TRIM)
        before=set(bpy.context.scene.objects)
        for j in range(7):
            xx=side*((j+.5)*width/14)
            block("Gate plank",(xx,.04,h/2),(width/14-.009,.14,h-.025),RED if palace else WOOD)
        for z in (.42,h*.49,h-.32):
            block("Cross brace",(side*width/4,.15,z),(width/2-.05,.16,.13),WOOD2)
        for j in range(5):
            for k in range(4):
                xx=side*(.25+k*(width/2-.53)/3)
                rivet=turned("Gate boss",(0,0,0),[(0,.038),(.021,.04),(.038,.026),(.044,.008)],GOLD,12)
                rivet.rotation_euler.x=PI/2
                rivet.location=(xx,-.03,.35+j*(h-.7)/4)
        root=parent_parts(set(bpy.context.scene.objects)-before,"Door pivot "+str(side),(side*width/2,.14,0))
        if not palace:
            root.rotation_euler.z=-side*1.23
    block("Stone sill",(0,0,.045),(width+.66,.75,.09),TRIM)
    if palace:
        block("Lintel",(0,0,h+.16),(width+.9,.65,.32),RED)
    else:
        archive(width/2,h,0)


def archive(radius,spring,y,broken=False):
    for j in range(15):
        if broken and j in (3,4):
            continue
        a,b=j*PI/15+.004,(j+1)*PI/15-.004
        rows=[[(r*math.cos(t),yy,spring+r*math.sin(t)) for r,t in [(radius,a),(radius+.44,a),(radius+.44,b),(radius,b)]]
              for yy in (y-.34,y+.34)]
        w.bevel(w.rings("Arch voussoir",rows,mat(TRIM),False),.013)
    for s in (-1,1):
        block("Springer",(s*(radius+.22),y,spring/2),(.44,.68,spring),TRIM)


def floor(width,depth,key,damage=False):
    nx=max(2,round(width/.82))
    ny=max(2,round(depth/.59))
    for i in range(nx):
        for j in range(ny):
            dx,dy=width/nx,depth/ny
            x,y=(i+.5)*dx-width/2,(j+.5)*dy-depth/2
            corners=[(-.5,-.5),(.48,-.5),(.5,-.46),(.5,.5),(-.47,.5),(-.5,.46)]
            if damage and (i+j)%7==0:
                corners[1]=(.32,-.5)
                corners[2]=(.5,-.28)
            rows=[[(x+a*(dx-.012),y+b*(dy-.012),z) for a,b in corners] for z in (-.09,-.006,.003)]
            w.bevel(w.rings("Flagstone",rows,mat(key),False),.005)


def road():
    verts=[]
    faces=[]
    for j in range(25):
        for i in range(13):
            x=i*.6-3.6
            side=max(0,abs(x)-1.7)
            z=-.025+.015*math.sin(i*.9+j*.37)+side*(.1+.11*math.sin(j*.31+i))
            verts.append((x,j*.5-6,z))
            if i and j:
                a=len(verts)-1
                faces.append((a-14,a-13,a,a-1))
    ob=w.mesh("Crowned earthen track",verts,faces,mat("T03-earth"),True)
    ob.modifiers.new("Bank depth","SOLIDIFY").thickness=.2
    for j in range(44):
        x=rng.choice((-1,1))*rng.uniform(1.1,3.55)
        chip((x,rng.uniform(-5.8,5.8),max(0,abs(x)-1.7)*.07),rng.uniform(.05,.22),"T03-gravel")


def shelter():
    for x in (-1.8,1.8):
        for y in (-1.2,1.2):
            beam("Shelter post",(x,y,0),(x+.025,y,2.24),.13,.14)
            beam("Knee brace",(x,y,1.73),(x-math.copysign(.5,x),y,2.20),.075,.085)
    for y in (-1.2,1.2):
        block("Tie beam",(0,y,2.19),(4.2,.16,.17),WOOD)
    for j in range(35):
        x=(j-17)*.126
        for s in (-1,1):
            beam("Reed roof bundle",(x,s*1.67,2.22+rng.uniform(-.05,.05)),(x,0,2.97),.15,.115,HEMP)
    masonry(3.8,.65,1.35)


def facade(variant=0):
    block("Plastered lower wall",(0,.12,1.42),(4.7,.29,2.84),LIME)
    for x in (-2.27,-.7,.7,2.27):
        block("Exposed vertical stud",(x,-.05,1.42),(.13,.15,2.84),WOOD)
    block("Door blade",(0,-.09,1.03),(1.22,.10,2.06),WOOD2)
    for x in (-1.46,1.46):
        panel(x,1.06,.99,1.15,y=-.095)
    block("Wall plate",(0,0,2.77),(4.8,.35,.19),WOOD)
    tile_roof(5.0,2.1,2.87,1.00,SLATE)
    if variant:
        for x in (-1.95,-.98):
            beam("Awning brace",(x,-.08,1.79),(x,-.74,2.17),.058,.062)
        for j in range(9):
            shade=block("Shutter awning",(-2.14+j*.17,-.45,2.29),(.169,.88,.035),WOOD2)
            shade.rotation_euler.x=.13
        block("Stone sill",(-1.45,-.18,.98),(1.48,.40,.12),TRIM)


def stairs(broken=False):
    for j in range(7):
        if broken and j in (3,4):
            continue
        block("Stair tread",(0,.28*j,.085*(j+1)),(1.42,.31,.17*(j+1)),TRIM,.021)
    for s in [-1,1]:
        beam("Stair curb",(s*.74,-.1,.1),(s*.74,1.83,1.26),.11,.17,TRIM)


def room():
    floor(7,6,"T01-paving")
    for s in (-1,1):
        block("Room side wall",(s*3.5,0,1.49),(.2,6,2.98),LIME)
    for x,width in ((-2.1,2.8),(2.1,2.8)):
        block("Entry wall",(x,-3,1.49),(width,.2,2.98),LIME)
    block("Rear plaster",(0,3,1.5),(7,.20,3),LIME)
    for x in (-2.85,0,2.85):
        block("Exposed tie",(x,0,2.91),(.16,6,.2),WOOD)
        panel(x,1.08,1.26,1.16,y=2.86)
    block("Wood ceiling",(0,0,3.11),(7.2,6.2,.11),WOOD2)


def repair():
    for x in (-1.12,1.12):
        for y in (-.38,.38):
            beam("Trestle leg",(x,y,.02),(x*.87,y*.64,.78),.093,.10)
        block("Trestle crossbar",(x,0,.77),(.16,1,.12),WOOD)
    for j in range(3):
        block("Bench board",(0,(j-1)*.22,.87),(2.68,.216,.12),WOOD2)
    beam("Workpiece",(-1.21,0,.98),(1.04,.16,1.13),.13,.11,WOOD2)


def architecture(i):
    if i in (1,10): gate(i==1)
    elif i==2:
        footing(0,0)
        block("Gallery crossbeam",(0,0,3.71),(3.98,.32,.23),RED)
        for s in (-1,1):
            beam("Bracket arm",(s*.13,0,3.12),(s*.62,0,3.58),.15,.19,WOOD2)
    elif i==3: tile_roof(4,5.7,0,1.42)
    elif i==4: floor(4,4,"T01-paving",True)
    elif i==5:
        block("Lime wall",(0,.08,1.97),(4,.35,3.94),"T01-plaster")
        panel(0,1.55,2.7,1.67,RED,-.14)
        block("Coping",(0,0,3.97),(4.04,.48,.14),TILE)
    elif i==6:
        for s in [-1,1]: footing(s*1.97,0,4.29)
        block("Audience tie",(0,0,4.31),(4.4,.42,.38),RED)
        block("Painted architrave",(0,0,4.03),(3.8,.21,.12),WOOD2)
    elif i==7:
        for j in range(3): block("Step",(0,j*.32,.045*(j+1)),(4.8,.335,.09*(j+1)),TRIM)
        for s in (-1,1): block("Channel kerb",(s*.115,-.40,.019),(.09,1,.038),SLATE)
    elif i==8: road()
    elif i==9: shelter()
    elif i==11:
        masonry(4,2.8,0,.83)
        block("Parapet cap",(0,0,2.85),(4.03,.95,.12),TRIM)
    elif i==12:
        floor(5.6,4,TRIM,True)
        for j in range(8): block("Gutter grate",(2.69,(j-3.5)*.50,.008),(.22,.38,.02),SLATE)
    elif i==13: facade()
    elif i==14: repair()
    elif i==15:
        floor(4,2.5,TRIM)
        masonry(4,.78,1.1)
        for x in (-1.5,0,1.5):
            block("Merlon",(x,1.1,.99),(.81,.51,.46),STONE,.027)
            block("Merlon cap",(x,1.1,1.23),(.86,.55,.09),TRIM)
    elif i==16:
        for x in (-1.8,1.8):
            for y in (-1,1): footing(x,y,2.7,WOOD)
        tile_roof(4.8,3.45,2.77,1.12,SLATE)
    elif i==17:
        for x,h in ((-1.48,1.23),(-.79,.63),(.64,.37),(1.36,.98)):
            masonry(.70,h,0,.57,cx=x)
        for j in range(8): chip((rng.uniform(-1.2,1.2),rng.uniform(-.9,-.28),0),rng.uniform(.13,.34),STONE)
        before=set(bpy.context.scene.objects)
        vessel("Basket")
        for x,y,z,r in [(-.07,0,.15,.08),(.06,.03,.17,.075),(.01,-.06,.21,.06)]:
            chip((x,y,z),r,STONE)
        basket=parent_parts(set(bpy.context.scene.objects)-before,"StoneBasket",(0,0,0))
        basket.location=(.68,.35,-.42)
        basket.scale=(1.5,1.5,1.5)
    elif i==18:
        archive(1.11,1.35,0,True)
        for side in (-1,1):
            masonry(.44,1.35,0,.68,cx=side*1.33)
            for j in range(6):
                x=(j+.5)*1.10/6
                h=1.35+math.sqrt(1.11**2-(x+.09)**2)
                block("Door board",(side*x,0,h/2),(.177,.16,h),WOOD)
            for z in (.39,1.64):
                block("Cross rail",(side*.55,-.11,z),(1.02,.08,.10),WOOD2)
            block("Bar rest",(side*.70,-.17,1.04),(.12,.22,.08),TRIM)
            block("Bar keeper",(side*.70,-.265,1.12),(.12,.04,.19),TRIM)
        before=set(bpy.context.scene.objects)
        block("Oak crossbar",(0,-.166,1.15),(1.83,.132,.14),WOOD2)
        parent_parts(set(bpy.context.scene.objects)-before,"GateBar",(0,-.166,1.15))
        beam("Fallen lintel",(-1.39,-.28,.05),(-.90,-.51,.40),.15,.19)
    elif i==19:
        stairs(True)
        beam("Split stringer",(-.53,.5,.18),(.86,1.28,.49),.15,.14)
    elif i==20: room()


def chip(p,r,key):
    shape=[(math.cos(j*TAU/7)*rng.uniform(.76,1.23),math.sin(j*TAU/7)*rng.uniform(.76,1.23)) for j in range(7)]
    rows=[[(p[0]+a*r*scale,p[1]+b*r*.75*scale,p[2]+z*r+rng.uniform(0,.03*r)) for a,b in shape] for scale,z in ((.80,0),(1,.26),(.61,.74))]
    return w.bevel(w.rings("Chipped fragment",rows,mat(key),False),r*.04)


def export_kit(code, category):
    src=w.SOURCE/code
    dest=w.MODELS/category
    src.mkdir(parents=True,exist_ok=True)
    dest.mkdir(parents=True,exist_ok=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(src/(code+".blend")),compress=True)
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile(compress=True)
    # The scene meshes share the same tileable maps across acts.
    # Bind external images after export to avoid per-mesh ORM image baking.
    for m in bpy.data.materials:
        if m.use_nodes:
            for node in list(m.node_tree.nodes):
                if node.type=="TEX_IMAGE":
                    m.node_tree.nodes.remove(node)
    meshes=[ob for ob in bpy.context.scene.objects if ob.type=="MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for ob in meshes:
        ob.modifiers.new("Runtime triangles","TRIANGULATE")
        ob.select_set(True)
    bpy.context.view_layer.objects.active=meshes[0]
    bpy.ops.object.convert(target="MESH")
    groups={ob.parent for ob in meshes}
    for parent in groups:
        group=[ob for ob in bpy.context.scene.objects if ob.type=="MESH" and ob.parent==parent]
        bpy.ops.object.select_all(action="DESELECT")
        for ob in group:
            ob.select_set(True)
        bpy.context.view_layer.objects.active=group[0]
        if len(group)>1:
            bpy.ops.object.join()
        bpy.context.object.name=(parent.name if parent else code)+" geometry"
    path=dest/(code+".gltf")
    bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLTF_SEPARATE",export_animations=False,export_tangents=True)
    doc=json.loads(path.read_text())
    doc["images"]=[]
    doc["textures"]=[]
    for m in doc["materials"]:
        key=m["name"]
        rgb,_,rough,metal=PALETTES[key]
        pbr=m.setdefault("pbrMetallicRoughness",{})
        pbr.update(baseColorFactor=[1,1,1,1],roughnessFactor=1.0,metallicFactor=metal)
        for channel in ("color","normal","rough"):
            img=LIB/(key+"-"+channel+".jpg")
            idx=len(doc["images"])
            doc["images"].append({"uri":os.path.relpath(img,dest)})
            doc["textures"].append({"source":idx})
            if channel=="color":
                pbr["baseColorTexture"]={"index":idx}
            elif channel=="normal":
                m["normalTexture"]={"index":idx,"scale":.45}
            else:
                # Grayscale maps replicate to G and B. Correct the metal channel
                # for bronze using a packed texture with a constant blue channel.
                if metal:
                    from PIL import Image
                    packed=LIB/(key+"-mr.jpg")
                    if not packed.exists():
                        g=Image.open(img).convert("L")
                        Image.merge("RGB",(Image.new("L",g.size,255),g,Image.new("L",g.size,255))).save(packed,quality=93)
                    doc["images"][idx]["uri"]=os.path.relpath(packed,dest)
                pbr["metallicRoughnessTexture"]={"index":idx}
    path.write_text(json.dumps(doc,ensure_ascii=False,separators=(",",":")))


def ringline(name,r,z,tube,key,x=0,y=0,ratio=1):
    return cord(name,[(x+r*math.cos(t*TAU/32),y+ratio*r*math.sin(t*TAU/32),z) for t in range(33)],tube,key)


def item(name,offset,build,*args):
    before=set(bpy.context.scene.objects)
    build(*args)
    group=parent_parts(set(bpy.context.scene.objects)-before,name,(0,0,0))
    group.location=offset
    return group


def screen():
    for j in range(3):
        def leaf():
            panel(0,.31,.70,1.52,WOOD)
            block("Silk backing",(0,.035,1.02),(.59,.019,1.35),HEMP)
            block("Skirt panel",(0,0,.23),(.67,.065,.19),RED)
            for s in [-1,1]:
                block("Foot",(s*.29,0,.072),(.08,.27,.144),WOOD)
        group=item("Screen leaf "+str(j),(j*.674-.674,abs(j-1)*.124,0),leaf)
        group.rotation_euler.z=(1-j)*.33


def umbrella():
    turned("Bamboo shaft",(0,0,0),[(0,.023),(.18,.023),(.22,.014),(1.01,.014),(1.06,.019)],WOOD2,24)
    n=24
    rings=[]
    for rad,height in ((.009,1.03),(.18,1.006),(.41,.925),(.61,.789)):
        rings.append([(rad*math.cos(a*TAU/n),rad*math.sin(a*TAU/n),height+.018*(a%2)*rad/.61) for a in range(n)])
    ob=w.rings("Oiled canopy",list(reversed(rings)),mat(HEMP))
    # Remove the wide cap to expose the underside and ribs.
    import bmesh
    bm=bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    bm.faces.remove(bm.faces[0])
    bm.to_mesh(ob.data)
    bm.free()
    ob.modifiers.new("Cloth edge","SOLIDIFY").thickness=.004
    for j in range(12):
        a=j*TAU/12
        cord("Bamboo rib",[(r*math.cos(a),r*math.sin(a),z-.009) for r,z in ((0,1.03),(.18,1.006),(.41,.925),(.61,.789))],.005,WOOD2,6)
        cord("Stretcher",[(0,0,.81),(.31*math.cos(a),.31*math.sin(a),.952)],.006,WOOD2,6)


def vessel(kind):
    profiles={
        "Cup":[(0,.031),(.008,.033),(.012,.026),(.033,.044),(.060,.051),(.062,.047),(.040,.039),(.013,.018)],
        "Jar":[(0,.10),(.04,.12),(.12,.165),(.24,.15),(.29,.09),(.33,.082),(.34,.091),(.346,.082),(.32,.074),(.25,.08)],
        "Flask":[(.01,.038),(.032,.073),(.13,.103),(.25,.08),(.29,.028),(.33,.026),(.33,.02),(.294,.021)],
        "Basket":[(.005,.113),(.03,.12),(.16,.162),(.21,.173),(.219,.17),(.207,.159),(.045,.112),(.022,.107)],
        "Bowl":[(0,.068),(.012,.07),(.027,.083),(.084,.154),(.091,.151),(.083,.142),(.025,.074)],
        "Grain sack":[(.003,.14),(.048,.196),(.17,.19),(.33,.14),(.38,.047),(.43,.065),(.432,.046)]}
    data=profiles[kind]
    key={"Flask":HIDE,"Basket":HEMP,"Grain sack":HEMP,"Jar":"T01-tile","Bowl":WOOD2,"Cup":"T01-plaster"}[kind]
    ratio=.69 if kind in ("Flask","Grain sack") else 1
    turned(kind,(0,0,0),data,key,40,ratio)
    if kind=="Basket":
        for j in range(10): ringline("Woven course",.119+j*.0059,.029+j*.020,.004,CORD)
        for j in range(20):
            a=j*TAU/20
            cord("Basket upright",[(r*math.cos(a),r*math.sin(a),z) for r,z in ((.117,.012),(.143,.105),(.171,.215))],.004,WOOD2,6)
        cord("Split cane handle",[(.17*math.cos(j*PI/20),0,.214+.19*math.sin(j*PI/20)) for j in range(21)],.009,WOOD2)
    if kind in ("Grain sack","Flask"):
        for j in range(3): ringline("Neck binding",data[-3][1]+.004,data[-3][0]-.006*j,.005,CORD,ratio=ratio)


def lantern(kind):
    r,h=(.146,.39) if kind else (.215,.46)
    shape=[(.021,r*.64),(.067,r*.94),(.11,r),(.76*h,r),(.89*h,r*.95),(h,r*.68)]
    turned("Paper shade",(0,0,0),shape,HEMP,12)
    for z,rad in shape[::2]:
        ringline("Binding",rad,z,.009,WOOD)
    for j in range(12):
        a=TAU*j/12
        cord("Shade rib",[(rad*math.cos(a),rad*math.sin(a),z) for z,rad in shape],.006,WOOD,6)
    turned("Foot",(0,0,0),[(0,r*.79),(.016,r*.8),(.041,r*.63)],WOOD,24)
    if not kind: cord("Hanging bail",[(-r*.6,0,h),(-r*.42,0,h+.095),(0,0,h+.134),(r*.42,0,h+.095),(r*.6,0,h)],.007,CORD)


def cabinet(shelf):
    h=1.08 if shelf else .86
    for x in (-.42,.42):
        for y in (-.18,.18): block("Upright",(x,y,h/2),(.053,.058,h),WOOD)
    for z in (.09,.50,h-.023): block("Shelf",(0,0,z),(.91,.42,.046),WOOD2)
    if not shelf:
        block("Boarded back",(0,.19,h/2),(.85,.035,h-.10),WOOD)
        for s in (-1,1):
            block("Panelled door",(s*.207,-.20,.46),(.398,.05,.69),WOOD2)
            block("Recessed field",(s*.207,-.229,.45),(.304,.018,.57),WOOD)
            turned("Catch",(s*.065,-.249,.50),[(0,.019),(.023,.019)],GOLD,16)


def blanket(width,length,height,key):
    nx,ny=24,28
    v=[]
    for j in range(ny+1):
        y=length*(j/ny-.5)
        for k in range(nx+1):
            x=width*(k/nx-.5)
            z=height+.018*math.sin(x*22+y*3)*(.4+.6*math.cos(PI*y/length)**2)+.009*math.cos(y*27+x*2)
            v.append((x,y,z))
    f=[(a,a+1,a+nx+2,a+nx+1) for j in range(ny) for k in range(nx) for a in [j*(nx+1)+k]]
    ob=w.mesh("Woven cover",v,f,mat(key),True)
    ob.modifiers.new("Bound hem","SOLIDIFY").thickness=.015


def bed():
    for x in (-.54,.54):
        for y in (-.96,.96):
            block("Foot",(x,y,.19),(.12,.12,.38),WOOD)
    block("Bed frame",(0,0,.336),(1.24,2.12,.153),WOOD)
    block("Tick mattress",(0,0,.447),(1.16,2.05,.103),HEMP,.034)
    blanket(1.20,1.30,.511,BLUE)
    block("Head bolster",(0,.80,.556),(.77,.33,.14),HEMP,.06)


def hidden(i):
    if i==19:
        rows=[]
        for j,(x,r) in enumerate(((-.04,.001),(-.029,.008),(-.016,.011),(.016,.011),(.03,.008),(.04,.001))):
            rows.append([(x,r*math.cos(k*TAU/16),.007+r*.54*math.sin(k*TAU/16)) for k in range(16)])
        w.rings("Loom shuttle",rows,mat(WOOD2))
        for j in range(9):
            cord("Wound thread",[((j-4)*.0023,.0112*math.cos(k*TAU/18),.007+.0061*math.sin(k*TAU/18)) for k in range(19)],.0009,BLUE,6)
    elif i==20:
        rows=[[(x,-.015,.001),(x,.015,.001),(x,.015,h),(x,-.015,h)] for x,h in ((-.045,.017),(.045,.002))]
        w.bevel(w.rings("Worn wedge",rows,mat(WOOD2),False),.0009)
        for j in range(3): cord("Tool mark",[(-.032,-.011+j*.006,.016),(-.026,-.008+j*.006,.015)],.0007,WOOD)
    else:
        # Eight-sided loop leaves an actual hole for the wrist cord.
        pts=[(-.035,-.012),(-.029,-.017),(.029,-.017),(.035,-.010),(.035,.010),(.029,.017),(-.029,.017),(-.035,.012)]
        rings=[[(x,y,z) for x,y in pts] for z in (0,.006)]
        for z in (0,.006):
            rings.append([(-.023+.0037*math.cos(math.atan2(y,x+.023)),.0037*math.sin(math.atan2(y,x+.023)),z) for x,y in pts])
        f=[]
        for a,b in ((0,1),(1,3),(3,2),(2,0)):
            for j in range(8): f.append((8*a+j,8*a+(j+1)%8,8*b+(j+1)%8,8*b+j))
        w.bevel(w.mesh("Watch tally",[p for row in rings for p in row],f,mat(WOOD2)),.0006)
        cord("Wrist loop",[(-.023,0,.005),(-.025,0,.014),(-.045,.006,.013),(-.061,.003,.006),(-.055,-.005,.003),(-.024,0,0)],.0012,CORD)


def prop(i,suffix):
    if i==6: screen()
    elif i==7: umbrella()
    elif i==9:
        item("Tea cup",(-.26,0,0),vessel,"Cup")
        item("Serving dish",(-.26,.015,0),vessel,"Bowl")
        block("Folded petition",(.11,.03,.009),(.24,.16,.018),"T01-plaster",.003)
        for j in range(2):
            roll=turned("Document roll",(0,0,0),[(0,.021),(.008,.028),(.28,.028),(.289,.02)],HEMP)
            roll.rotation_euler.y=PI/2
            roll.location=(-.08,-.12-.063*j,.028)
    elif i==10:
        item("Hanging lantern",(-.25,0,0),lantern,0)
        item("Desk lantern",(.25,0,0),lantern,1)
    elif i==11: cabinet(suffix=="-shelf")
    elif i==12:
        blanket(.73,1.67,.032,HEMP)
        item("Water flask",(.52,.37,0),vessel,"Flask")
        item("Provisions",(.56,-.26,0),vessel,"Grain sack")
    elif i==13:
        beam("Mallet haft",(-.31,-.14,.038),(-.31,.20,.059),.032,.031,WOOD2)
        block("Mallet head",(-.31,.17,.059),(.162,.09,.094),WOOD)
        block("Plane sole",(0,0,.043),(.089,.27,.078),WOOD2)
        beam("Plane iron",(0,-.038,.05),(0,.018,.14),.061,.012,"T01-bronze")
        beam("Rule",(.17,-.15,.009),(.21,.27,.009),.034,.018,WOOD2)
        for j in range(11): block("Division",(.172+j*.0027,-.112+j*.031,.019),(.016,.003,.002),WOOD)
    elif i==14:
        for j,k in enumerate(("Jar","Basket","Bowl","Grain sack")):
            item(k,((j%2-.5)*.49,(j//2-.5)*.48,0),vessel,k)
    elif i==15:
        for j in range(3): block("Rough stock",(-.25+j*.20,0,.075+j%2*.015),(.167,1.24-j*.071,.15),WOOD)
        for j in range(2): chip((.49,.33*j,0),.17+j*.03,STONE)
        for j in range(5): ringline("Coiled line",.116+j*.012,.015,.009,CORD,.51,-.42)
    elif i==16:
        for x in (-.54,.54):
            for s in (-1,1): beam("Cross foot",(x,s*.30,0),(x,-s*.14,.86),.073,.073)
        for z in (.26,.64): block("Warning rail",(0,0,z),(1.54,.07,.092),WOOD2)
        block("Hanging marker",(.19,-.063,.56),(.18,.031,.23),RED)
    elif i==17: bed()
    elif i==18:
        for x in (-.31,.31):
            for y in (-.19,.19): block("Leg",(x,y,.24),(.055,.055,.48),WOOD)
        block("Tea table",(0,0,.497),(.78,.50,.048),WOOD2)
    else: hidden(i)


def tree(height,leaves):
    def limb(p,d,length,r,depth):
        d=Vector(d).normalized()
        end=p+d*length
        mid=p+d*.55*length+Vector((rng.uniform(-.12,.12),rng.uniform(-.12,.12),.03))*length
        rows=[]
        for pt,rad in ((p,r),(mid,r*.8),(end,r*.49)):
            axis=d.cross(Vector((0,1,0))).normalized()
            perp=d.cross(axis)
            rows.append([pt+rad*(axis*math.cos(a*TAU/8)+perp*math.sin(a*TAU/8)) for a in range(8)])
        w.rings("Tapered bough",rows,mat(WOOD))
        if depth:
            for j in range(3 if depth==2 else 2):
                a=rng.random()*TAU
                off=Vector((math.cos(a),math.sin(a),rng.uniform(-.14,.46)))
                limb(mid if j==1 else end,d*.77+off,length*rng.uniform(.50,.72),r*.49,depth-1)
        elif leaves:
            verts=[]; faces=[]
            for j in range(20):
                c=end+Vector(tuple(rng.uniform(-.25,.25)*height*.4 for _ in range(3)))
                a=rng.random()*TAU
                v=Vector((math.cos(a),math.sin(a),-.26))*height*.065
                side=Vector((-v.y,v.x,.047*height))*.42
                n=len(verts)
                verts.extend((c-v,c+side,c+v,c-side,c+Vector((0,0,.013*height))))
                faces.extend([(n+t,n+(t+1)%4,n+4) for t in range(4)])
            ob=w.mesh("Leaf sprays",verts,faces,mat("T03-leaf"),True)
            ob.modifiers.new("Leaf underside","SOLIDIFY").thickness=.0016
    limb(Vector((0,0,0)),(.12,.04,1),height*.37,height*.038,4)


def environment(i):
    if i==1: tree(4.25,False)
    elif i==2:
        item("Roadside sapling",(0,0,0),tree,2.65,True)
        for j in range(3): item("Hedgerow "+str(j),((j-1)*.8,1.05,0),tree,.5+j*.14,True)
    elif i==3:
        for j in range(4):
            x=(j-1.5)*3.8
            def house():
                h=rng.uniform(2.25,3.2)
                block("Distant wall",(0,0,h/2),(3.25,3.64,h),LIME)
                rows=[[(-1.89,y,h-.08),(1.89,y,h-.08),(1.89,0,h+1.13),(-1.89,0,h+1.13)] for y in (-2.05,2.05)]
                w.mesh("Roof shell",[p for row in rows for p in row],[(0,1,2,3),(7,6,5,4),(0,3,7,4),(1,5,6,2),(0,4,5,1)],mat(SLATE))
            item("Roofline "+str(j),(x,rng.uniform(-1.1,1.1),0),house)
    else:
        for j in range(8): item("Loose fragment "+str(j),((j%4)*.24,(j//4)*.27,0),chip,(0,0,0),rng.uniform(.052,.115),(TRIM,SLATE,WOOD,STONE)[j%4])


def generate(code):
    global rng
    i=int(code[4:6])
    rng=random.Random(500+i)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system="METRIC"
    if code[3]=="A":
        if code=="YC-A13-shutter":
            facade(1)
        else:
            architecture(i)
        category="architecture"
    elif code[3]=="P":
        prop(i,code[6:])
        category="props"
    else:
        environment(i)
        category="environment"
    export_kit(code,category)


if __name__=="__main__":
    for code in sys.argv[sys.argv.index("--")+1:]:
        generate(code)
