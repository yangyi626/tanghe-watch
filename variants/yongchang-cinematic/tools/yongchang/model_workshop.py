"""Build editable palace props and their runtime GLBs with Blender 4.0."""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "art-source/yongchang"
MODELS = ROOT / "assets/yongchang/models"
MAPS = ROOT / "assets/yongchang/materials"
tau = math.tau


def finish(name, obj, mat):
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def surface(name, rgb, rough=.6, metal=0, grain=False):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    bs = nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (*rgb, 1)
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["Metallic"].default_value = metal
    if grain:
        # Diffuse tint is baked for use by glTF's core metallic-roughness shader.
        from PIL import Image, ImageChops
        texdir = SOURCE / "joinery-textures"
        texdir.mkdir(exist_ok=True)
        path = texdir / (name + ".jpg")
        if not path.exists():
            base = Image.open(MAPS / "wood_planks_grey_Diffuse.jpg").convert("RGB").resize((1024,1024))
            tint = Image.new("RGB", base.size, tuple(round(255*c**(1/2.2)) for c in rgb))
            ImageChops.multiply(base,tint).save(path,quality=91)
        for p, socket in [(path, "Base Color"), (MAPS/"wood_planks_grey_nor_gl.jpg","Normal")]:
            node = nodes.new("ShaderNodeTexImage")
            node.image = bpy.data.images.load(str(p), check_existing=True)
            if socket == "Normal":
                node.image.colorspace_settings.name = "Non-Color"
                nm = nodes.new("ShaderNodeNormalMap")
                nm.inputs["Strength"].default_value = .22
                link(node.outputs[0], nm.inputs["Color"])
                link(nm.outputs[0], bs.inputs[socket])
            else:
                link(node.outputs[0],bs.inputs[socket])
    return mat


def bevel(obj, width):
    if width:
        mod = obj.modifiers.new("Edge tooling","BEVEL")
        mod.width = width
        mod.segments = 3
        norm = obj.modifiers.new("Planar normals", "WEIGHTED_NORMAL")
        norm.keep_sharp = True
    return obj


def block(name, location, size, mat, edge=.005):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return bevel(finish(name,obj,mat),edge)


def mesh(name, verts, faces, mat, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    layer = data.uv_layers.new(name="Workshop UV")
    for face in data.polygons:
        face.use_smooth = smooth
        axis = max(range(3), key=lambda k: abs(face.normal[k]))
        u,v = [(1,2),(0,2),(0,1)][axis]
        for j in face.loop_indices:
            co = data.vertices[data.loops[j].vertex_index].co
            layer.data[j].uv = (co[u],co[v])
    obj = bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    return finish(name,obj,mat)


def rings(name, rows, mat, smooth=True):
    n = len(rows[0])
    faces = [tuple(reversed(range(n)))]
    for i in range(len(rows)-1):
        for j in range(n):
            a = i*n+j
            b = i*n+(j+1)%n
            faces.append((a,b,b+n,a+n))
    faces.append(tuple(range((len(rows)-1)*n,len(rows)*n)))
    return mesh(name,[p for row in rows for p in row],faces,mat,smooth)


def lathe(name, pos, profile, mat, n=48, ratio=1):
    return rings(name,[[(pos[0]+r*math.cos(tau*i/n),pos[1]+ratio*r*math.sin(tau*i/n),pos[2]+h)
                        for i in range(n)] for h,r in profile],mat)


def tube(name, points, radius, mat, n=12):
    pts = [Vector(p) for p in points]
    rows = []
    for i, p in enumerate(pts):
        tangent = (pts[min(i+1,len(pts)-1)]-pts[max(0,i-1)]).normalized()
        a = tangent.cross(Vector((0,1,0)))
        if a.length < .01:
            a = tangent.cross(Vector((0,0,1)))
        a.normalize()
        b = tangent.cross(a)
        rows.append([p+radius*(a*math.cos(tau*j/n)+b*math.sin(tau*j/n)) for j in range(n)])
    return rings(name,rows,mat)


def rail(name, a, b, w, d, mat):
    a,b = Vector(a), Vector(b)
    ob = block(name,(a+b)/2,(w,d,(b-a).length),mat,min(w,d)*.12)
    ob.rotation_euler = (b-a).to_track_quat("Z","Y").to_euler()
    return ob


def blank():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    global walnut, edgewood, bronze, patina, silk, paper, stone
    walnut = surface("Chestnut heartwood",(.54,.29,.16),grain=True)
    edgewood = surface("Dark lacquer",(.28,.13,.072),.39,grain=True)
    bronze = surface("Rubbed bronze",(.44,.27,.109),.37,.74)
    patina = surface("Oxidised recess",(.094,.106,.071),.63,.58)
    silk = surface("Faded damask",(.20,.24,.20),.83)
    paper = surface("Warm paper",(.63,.51,.34),.89)
    stone = surface("Warm chalcedony",(.54,.46,.32),.34)


def save(code, category):
    directory = SOURCE / code
    directory.mkdir(exist_ok=True)
    dest = MODELS / category
    dest.mkdir(exist_ok=True, parents=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(directory/(code+".blend")),compress=True)
    # Fuse static joinery by parent; preserve real moving pivots and their subtrees.
    for group in {ob.parent for ob in bpy.context.scene.objects if ob.type=="MESH"}:
        objs = [ob for ob in bpy.context.scene.objects if ob.type=="MESH" and ob.parent==group]
        bpy.ops.object.select_all(action="DESELECT")
        for ob in objs:
            bpy.context.view_layer.objects.active = ob
            for mod in list(ob.modifiers):
                bpy.ops.object.modifier_apply(modifier=mod.name)
            ob.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs)>1:
            bpy.ops.object.join()
        bpy.context.object.name = ("Body" if group is None else group.name+" mesh")
    bpy.ops.export_scene.gltf(filepath=str(dest/(code+".glb")),export_animations=False)


def desk(width,depth,height, chair=False):
    w,d,h = width/2,depth/2,height
    thick = .055 if width<2 else .085
    block("Floating inset top",(0,0,h-thick/2),(width-.053,depth-.053,thick-.008),walnut,.009)
    for s in [-1,1]:
        block("Framing stile",(s*(w-.017),0,h-thick/2),(.034,depth,thick),edgewood)
        block("Framing rail",(0,s*(d-.017),h-thick/2),(width-.065,.034,thick),edgewood)
        for j in [-1,1]:
            x,y=s*(w-.067),j*(d-.066)
            rail("Splayed post",(x+s*.034,y+j*.023,.018),(x,y,h-thick),.063 if width<2 else .09,.065,walnut)
            block("End grain foot",(x+s*.033,y+j*.022,.02),(.074,.075,.04),edgewood)
            for k in [-1,1]:
                if k==s:
                    continue
                tube("Corner spandrel",[(x,y,h-.20),(x+k*.022,y,h-.165),(x+k*.065,y,h-.12),(x+k*.10,y,h-.112)],.018,walnut)
        block("Short apron",(s*(w-.069),0,h-thick-.052),(.05,depth-.13,.104),walnut)
        rail("Side stretcher",(s*(w-.047),-d+.064,.19),(s*(w-.047),d-.064,.19),.04,.047,edgewood)
        tube("Apron bead",[(-w+.074,s*(d-.053),h-thick-.083),(w-.074,s*(d-.053),h-thick-.083)],.008,edgewood)
        block("Long apron",(0,s*(d-.063),h-thick-.044),(width-.13,.045,.087),walnut)
    if not chair:
        return
    for s in [-1,1]:
        tube("Rear upright",[(s*(w-.065),d-.07,h-.07),(s*(w-.06),d-.045,h+.22),
                             (s*(w-.045),d+.04,h+.48),(s*(w-.052),d+.042,h+.54)],.025,edgewood,20)
        tube("Armrest",[(s*(w-.051),-d+.07,h+.18),(s*w,-d+.022,h+.215),
                         (s*(w+.014),0,h+.22),(s*(w-.052),d-.009,h+.28)],.024,walnut,20)
        rail("Arm support",(s*(w-.051),-d+.09,h),(s*(w-.048),-d+.08,h+.19),.032,.035,walnut)
    tube("Curved crest",[(i*.032,d+.041-.025*(i/10)**2,h+.54-.044*(i/10)**2) for i in range(-10,11)],.028,walnut,20)
    profile=[(h,.08,d-.085),(h+.12,.068,d-.094),(h+.29,.08,d-.048),(h+.45,.097,d+.021),(h+.53,.10,d+.042)]
    rows=[[(x,cy+y,z) for x,y in [(-r,-.012),(r,-.012),(r,.012),(-r,.012)]] for z,r,cy in profile]
    bevel(rings("S-curved back splat",rows,walnut,False),.008)


def chess():
    # A chipped Go stone has a lenticular polished edge and an irregular break.
    outline=[(.027*math.cos(t),.027*math.sin(t)) for t in [(-1.40+3.06*i/65) for i in range(66)]]
    outline += [(-.003,.022),(-.001,.018),(-.005,.013),(-.003,.009),(-.006,.004),
                (-.004,-.002),(-.007,-.008),(-.003,-.014),(-.004,-.018),(0,-.022)]
    rows=[]
    for z,scale in [(0,.79),(.001,.9),(.003,.98),(.005,1),(.0065,.98),(.008,.90),(.0095,.74),(.0105,.47)]:
        rows.append([(x*scale,y*scale,z) for x,y in outline])
    ob=rings("Fractured game stone",rows,stone)
    ob.data.materials.append(surface("Exposed mineral",(.37,.31,.22),.79))
    for f in ob.data.polygons:
        if len(f.vertices)==4 and (f.index-1)%len(outline)>=65:
            f.material_index=1
            f.use_smooth=False


def chest():
    w,d,h=.32,.23,.105
    block("Floor",(0,0,.012),(w,d,.024),walnut)
    for s in [-1,1]:
        block("Dovetailed end",(s*(w/2-.008),0,h/2),(.016,d,h),walnut,.002)
        block("Long side",(0,s*(d/2-.008),h/2),(w-.032,.016,h),walnut,.002)
        for j in [-1,1]:
            for k in range(3):
                block("Exposed pin",(s*(w/2-.004),j*(d/2-.009),.031+k*.025),(.009,.019,.009),edgewood,.001)
    block("Linen lining",(0,0,.026),(w-.036,d-.037,.006),silk,.002)
    pivot=bpy.data.objects.new("Lid hinge",None)
    bpy.context.collection.objects.link(pivot)
    pivot.location=(0,d/2,h)
    lid=block("Lid panel",(0,-d/2,.008),(w,d,.016),walnut)
    lid.parent=pivot
    for s in [-1,1]:
        fitting=block("Hinge leaf",(s*.099,-.026,.018),(.025,.065,.004),bronze,.001)
        fitting.parent=pivot
        tube("Hinge barrel",[(s*.099-.014,d/2,h),(s*.099+.014,d/2,h)],.0055,patina)
    pivot.rotation_euler.x=-1.23
    block("Hasp plate",(0,-d/2-.002,.078),(.032,.005,.041),bronze,.003)


def tally():
    # Arched back, paws, muzzle and a stamped flank on a single presentation half.
    pts=[(-.071,.007),(-.052,.003),(-.038,.005),(-.034,.013),(-.009,.014),
         (.009,.01),(.028,.011),(.038,.005),(.062,.005),(.064,.012),(.049,.018),
         (.046,.026),(.06,.029),(.072,.034),(.073,.043),(.065,.046),(.057,.048),
         (.052,.061),(.046,.059),(.043,.053),(.029,.05),(.009,.047),(-.015,.044),
         (-.039,.041),(-.055,.036),(-.058,.029),(-.051,.025),(-.044,.03),(-.042,.022),(-.06,.015)]
    rows=[[(x,y,z) for x,z in pts] for y in [.012,-.012]]
    bevel(rings("Cast token",rows,bronze,False),.0025)
    for side in [-1,1]:
        y=side*.0129
        for i in range(4):
            x=-.030+i*.016
            tube("Incised stripe",[(x-.004,y,.037+i*.001),(x+.003,y,.032+i*.001),(x+.005,y,.027+i*.001)],.0014,patina)
        tube("Brow",[(.047,y,.049),(.053,y,.048),(.056,y,.045)],.0017,patina)
        tube("Hind haunch",[(-.047,y,.023),(-.039,y,.031),(-.033,y,.031),(-.031,y,.026),(-.040,y,.015)],.0015,patina)


BUILDERS={"YC-P01":tally, "YC-P02":chess, "YC-P03":chest,
          "YC-P04":lambda:desk(3.30,1.2,.90), "YC-P05":lambda:desk(.60,.55,.43,True),
          "YC-P11":lambda:desk(1.30,.55,.42)}

if __name__=="__main__":
    for code in (sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else BUILDERS):
        blank()
        BUILDERS[code]()
        save(code,"props")
