class_name TangheImpactEffects
extends Node3D
## Bounded batched particles adapted from Small Magic's typed-array pool/lifetime approach.
## Reference: third_party/small-magic/src/fx.js and blast.js, © 2026 Patch, MIT.
## Native Godot implementation. No WebGPU solver or upstream textures are required.
const LIMITS:={"chip":96,"spark":72,"dust":36}
var pools:Dictionary={"chip":[],"spark":[],"dust":[]}
var batches:Dictionary={}
var rng:=RandomNumberGenerator.new()
var dropped:=0

func _ready()->void:
	rng.seed=1387
	for kind in LIMITS:
		var batch:=MultiMeshInstance3D.new()
		var mesh:Mesh
		var material:=StandardMaterial3D.new()
		if kind=="dust":
			var quad:=QuadMesh.new();quad.size=Vector2.ONE;mesh=quad
			material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
			material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			material.albedo_texture=_dust_texture()
		else:
			var cube:=BoxMesh.new();cube.size=Vector3.ONE;mesh=cube
			material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED if kind=="spark" else BaseMaterial3D.SHADING_MODE_PER_PIXEL
			material.roughness=0.95
		material.vertex_color_use_as_albedo=true
		mesh.surface_set_material(0,material)
		var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D;multi.use_colors=true;multi.mesh=mesh
		multi.instance_count=LIMITS[kind];multi.visible_instance_count=0
		batch.multimesh=multi;batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind!="chip" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(batch);batches[kind]=multi

func _dust_texture()->ImageTexture:
	var image:=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var p:=Vector2(x-31.5,y-31.5)/31.5
			var edge:=maxf(0,1.0-p.length())
			image.set_pixel(x,y,Color(1,1,1,pow(edge,1.6)*(0.78+0.22*sin(x*0.61+y*0.38))))
	return ImageTexture.create_from_image(image)

func emit_impact(point:Vector3,normal:Vector3,power:float,wood:bool=false,profile:String="stone")->void:
	var force:=clampf(power,0,1)
	for kind in LIMITS:
		var count:int=int({"chip":20+38*force,"spark":12+28*force,"dust":7+11*force}[kind])
		if profile=="body":count=int({"chip":2,"spark":0,"dust":3}[kind])
		elif profile=="steel":count=int({"chip":3,"spark":10+16*force,"dust":2}[kind])
		elif wood and kind=="spark":count=0
		for i in range(count):
			if pools[kind].size()>=LIMITS[kind]:dropped+=1;continue
			var outward:Vector3=(normal+Vector3(rng.randf_range(-1,1),rng.randf_range(0.1,1.2),rng.randf_range(-0.6,0.6))).normalized()
			var speed:float=rng.randf_range(1,4)*(0.6+force)
			var lifetime:float=rng.randf_range(0.45,0.85) if kind=="spark" else rng.randf_range(1.4,2.6)
			var size:float=rng.randf_range(0.045,0.15) if kind=="chip" else rng.randf_range(0.016,0.034) if kind=="spark" else rng.randf_range(0.35,0.7)
			var color:=Color("b69866") if wood else Color("a9b2b2")
			if kind=="spark":color=Color("ffc98a")
			elif kind=="dust":color=Color("afa28b") if wood else Color("9aa3a8")
			color=color.lightened(rng.randf_range(-0.15,0.15))
			pools[kind].append({"p":point+outward*rng.randf_range(0,0.28),"v":outward*speed*(0.25 if kind=="dust" else 1.0),"life":0.0,"max":lifetime,"size":size,"spin":rng.randf_range(-7,7),"angle":rng.randf()*TAU,"color":color})
	_flush()

func advance(delta:float)->void:
	for kind in pools:
		var active:Array=pools[kind]
		for i in range(active.size()-1,-1,-1):
			var p:Dictionary=active[i];p["life"]+=delta
			if p["life"]>=p["max"]:active.remove_at(i);continue
			p["v"].y+=delta*(0.3 if kind=="dust" else -12.0)
			p["v"]*=exp(-delta*(0.7 if kind=="dust" else 0.45))
			p["p"]+=p["v"]*delta
			if kind=="chip" and p["p"].y<0.04:
				p["p"].y=0.04;p["v"].y=absf(p["v"].y)*0.26;p["v"].x*=0.7;p["v"].z*=0.7
			p["angle"]+=p["spin"]*delta
	_flush()

func _flush()->void:
	for kind in pools:
		if not batches.has(kind):continue
		var multi:MultiMesh=batches[kind];multi.visible_instance_count=pools[kind].size()
		for i in range(pools[kind].size()):
			var p:Dictionary=pools[kind][i];var t:float=p["life"]/p["max"]
			var size:float=p["size"]*(lerpf(1,4,t) if kind=="dust" else maxf(0.02,1-t*t))
			var scale_vector:=Vector3(size,size,size)
			if kind=="spark":scale_vector.y*=3.6
			elif kind=="chip":scale_vector.z*=0.55
			var basis:=Basis(Vector3(0.6,0.3,0.7).normalized(),p["angle"]).scaled(scale_vector)
			multi.set_instance_transform(i,Transform3D(basis,p["p"]))
			var color:Color=p["color"]
			if kind=="dust":color.a=sin(PI*pow(t,0.7))*0.55
			multi.set_instance_color(i,color)

func clear()->void:
	for kind in pools:pools[kind].clear()
	dropped=0;_flush()

func active_count()->int:
	return pools["chip"].size()+pools["spark"].size()+pools["dust"].size()
