class_name TangheGateStage
extends Node3D
## A real guarded wall: opponents, hand-held weapons, damaged wood and a retreating ally.
var world: TangheWorld
var battle: TangheGuardEncounter
var effects: TangheImpactEffects
var opponents: Dictionary = {}
var warnings: Dictionary = {}
var planks: Array[MeshInstance3D] = []
var crates: Array[Node3D] = []
var helper: TangheCharacter
var helper_plank: MeshInstance3D
var defender: TangheCharacter
var g: TangheGeometry
var last_caption := ""
var caption_time := 0.0
var retreat_time := 0.0
var dawn_time := -1.0
var paused := false
var rescue_pose_set := false
var torch: OmniLight3D
var trail_nodes: Dictionary = {}
var trail_samples: Dictionary = {}
var fallen_clock: Dictionary = {}

func build(owner_world: TangheWorld, encounter: TangheGuardEncounter) -> void:
	world = owner_world; battle = encounter
	position = Vector3({"east": -5.0, "south": 0.0, "north": 5.0}[battle.gate], 0, -2.0)
	g = TangheGeometry.new(self)
	# Repaired masonry, two ladders and splintered braces keep the sea-side approach readable.
	for side in [-1,1]:
		for row in range(3):
			g.box(Vector3(side * 4.8, 0.18 + row * 0.32, -5.8), Vector3(0.8,0.29,1.8), "617172")
		for y in [0.3, 0.6, 0.9]:
			g.box(Vector3(side * 4.6, y, 3.4), Vector3(0.7,0.26,1.8), "84928a")
		for x in [-0.32,0.32]:
			g.beam(Vector3(side * 2.3 + x,-3.0,-11.3), Vector3(side * 2.3 + x,0.3,-8.7),0.055,"74634c")
		for i in range(8):
			g.beam(Vector3(side*2.3-0.32,-2.7+i*0.38,-11.0+i*0.30),Vector3(side*2.3+0.32,-2.7+i*0.38,-11.0+i*0.30),0.03,"74634c")
		g.box(Vector3(side*1.65,0.48,2.3),Vector3(0.12,1.1,0.14),"74634c")
		g.beam(Vector3(side*1.65,0,3.0),Vector3(side*1.65,0.9,2.25),0.065,"74634c")
	var braces := Node3D.new();add_child(braces)
	for i in range(6):
		var plank := g.box(Vector3(0,0.24+i*0.11,2.3),Vector3(3.4,0.10,0.09),"74634c",false,braces)
		plank.rotation.z = (i%2*2-1)*0.018; planks.append(plank)
	for index in range(battle.obstacles.size()):
		var crate := Node3D.new();add_child(crate)
		var pos: Vector2 = battle.obstacles[index]["position"]
		crate.position = Vector3(pos.x,0,pos.y)
		var timber := TangheGeometry.new(crate)
		for i in range(5): timber.box(Vector3(0,0.09+i*0.15,0),Vector3(1.0,0.13,0.9),"70573f")
		for x in [-0.4,0.4]: timber.box(Vector3(x,0.43,0.47),Vector3(0.07,0.9,0.06),"584732")
		timber.batch(); crates.append(crate)
	for i in range(15):
		var debris := g.box(Vector3(-4.8+fmod(i*1.67,9.5),0.045,-7.5+fmod(i*2.33,10.0)),Vector3(0.20+(i%3)*0.11,0.08,0.13),"888c80")
		debris.rotation.y = i*1.73
	for side in [-1,1]:
		g.box(Vector3(side*3.3,1.55,2.6),Vector3(0.08,3.1,0.09),"514b3f")
		var banner := PlaneMesh.new();banner.size = Vector2(0.85,1.7)
		var shader := Shader.new()
		shader.code = "shader_type spatial;render_mode cull_disabled;void vertex(){VERTEX.z+=sin(TIME*2.4+VERTEX.y*4.0)*0.09*(1.0-UV.y);}void fragment(){ALBEDO=vec3(0.19,0.25,0.27);ROUGHNESS=0.95;}"
		var cloth := ShaderMaterial.new();cloth.shader = shader
		var flag := g.mesh(banner,Vector3(side*3.75,2.35,2.6),cloth);flag.rotation_degrees.x = 90
	g.lantern(Vector3(-4.3,1.6,-2.8),false)
	g.lantern(Vector3(4.1,1.6,1.8),false)
	torch = OmniLight3D.new();torch.position = Vector3(-2.0,2.2,0)
	torch.light_color = Color("e6b983");torch.light_energy = 1.1;torch.omni_range = 7;torch.omni_attenuation = 2.0;add_child(torch)
	defender = TangheCharacter.new();add_child(defender)
	defender.build("veteran" if battle.gate == "south" and world.campaign.gate_supported("south") else "young_soldier" if battle.gate == "north" else "soldier" if battle.gate == "south" else "farmer")
	defender.position = Vector3(TangheGuardEncounter.WOUNDED.x,0,TangheGuardEncounter.WOUNDED.y)
	if battle.supported:
		helper = TangheCharacter.new();add_child(helper);helper.build("farmer" if battle.gate == "east" else "soldier")
		helper_plank = g.box(Vector3(0,1.03,-0.35),Vector3(1.8,0.12,0.16),"74634c",false,helper)
		helper_plank.hide()
	effects = TangheImpactEffects.new();add_child(effects)
	world.actor.equip_blade()
	world.camera.fov = 56
	world.sun.light_energy = 0.68
	g.batch()
	sync(0)

func sync(delta: float) -> void:
	if paused: return
	caption_time = maxf(0,caption_time-delta)
	if caption_time <= 0: last_caption = ""
	world.player.position = global_position + Vector3(battle.player_position.x,0.03,battle.player_position.y)
	world.player.velocity = Vector3.ZERO
	if battle.status!="victory":world.actor.rotation.y = atan2(-battle.facing.x,-battle.facing.y)
	else:world.actor.rotation.y=lerp_angle(world.actor.rotation.y,PI,minf(1,delta*2.0))
	world.actor.moving = (Input.get_vector("move_left","move_right","move_forward","move_back").length() > 0.1 or battle.action=="evade") and battle.status == "active"
	world.actor.combat_pose = battle.action
	world.actor.pose_progress = 0
	if battle.action == "attack":
		if battle.action_clock < battle.windup:
			world.actor.combat_pose = "windup";world.actor.pose_progress = battle.action_clock/battle.windup
		elif battle.action_clock < battle.windup+battle.active_seconds:
			world.actor.combat_pose = "strike";world.actor.pose_progress = (battle.action_clock-battle.windup)/battle.active_seconds
		else:
			world.actor.combat_pose = "recover";world.actor.pose_progress = (battle.action_clock-battle.windup-battle.active_seconds)/(battle.action_duration-battle.windup-battle.active_seconds)
	elif battle.action == "charge": world.actor.pose_progress = battle.charging/1.2
	elif battle.action in ["hurt","evade"]: world.actor.pose_progress = battle.action_clock/battle.action_duration
	if battle.rescue_progress > 0 and not battle.rescued:
		world.actor.combat_pose = "rescue";world.actor.moving = false
	if battle.status == "failed":
		world.actor.combat_pose = "down";world.actor.moving = false
	for enemy in battle.enemies:
		var id: int = enemy["id"]
		if not opponents.has(id): _make_opponent(id)
		var npc: TangheCharacter = opponents[id]
		var pos: Vector2 = enemy["position"]
		npc.position = Vector3(pos.x,0,pos.y)
		var facing: Vector2 = enemy["facing"]
		npc.rotation.y = atan2(-facing.x,-facing.y)
		npc.moving = enemy["moving"] and enemy["health"] > 0
		npc.combat_pose = "idle";npc.pose_progress = 0
		warnings[id].visible = enemy["phase"] == "windup" and battle.status == "active"
		warnings[id].position = Vector3(pos.x,0.035,pos.y);warnings[id].rotation.y = npc.rotation.y
		if enemy["phase"] == "windup":
			npc.combat_pose = "windup";npc.pose_progress = enemy["clock"]/(1.1 if battle.assisted else 0.78)
		elif enemy["phase"] == "recover":
			npc.combat_pose = "strike" if enemy["clock"] < 0.22 else "recover"
			npc.pose_progress = enemy["clock"]/0.22 if enemy["clock"] < 0.22 else minf(1,(enemy["clock"]-0.22)/0.7)
		elif enemy["phase"] == "stunned":
			npc.combat_pose = "hurt";npc.pose_progress = minf(1,enemy["clock"]/0.95)
		elif enemy["health"] <= 0:
			fallen_clock[id] = fallen_clock.get(id,0.0)+delta
			npc.combat_pose = "down";npc.rotation.x = -minf(1.48,fallen_clock[id]*4.5)
			npc.position.y = 0.08
		_update_trail(npc,id,delta)
	_update_trail(world.actor,-1,delta)
	for i in range(planks.size()): planks[i].visible = battle.barrier_health > (6-i)*16
	for i in range(crates.size()): crates[i].visible = battle.obstacles[i]["health"] > 0
	if helper != null:
		helper.position = Vector3(battle.helper_position.x,0,battle.helper_position.y)
		helper.moving = battle.helper_action != "waiting"
		helper_plank.visible = battle.helper_action == "carrying"
		helper.rotation.y = PI/2 if battle.helper_action == "carrying" else -PI/2
		helper.offer_weight = 0.65 if battle.helper_action == "carrying" else 0
	if battle.wounded and not rescue_pose_set:
		rescue_pose_set = true;defender.sit_down();defender.rotation.z = -0.25
	if battle.rescued:
		if defender.seated:defender.stand_up()
		retreat_time += delta
		defender.position = Vector3(-2.5,0,2.0+minf(3.3,retreat_time*0.60))
		defender.rotation.y = PI;defender.rotation.z = -0.10
		defender.moving = retreat_time < 5.5
		if retreat_time > 5.5: defender.hide()
	effects.advance(delta)
	world.shake = move_toward(world.shake,0,delta*0.5)
	if dawn_time >= 0:
		dawn_time += delta
		world.sun.light_color = world.sun.light_color.lerp(Color("e9c9a3"),minf(1,delta*0.3))
		world.sun.light_energy = move_toward(world.sun.light_energy,1.05,delta*0.06)
		world.sky_colors.sky_top_color=world.sky_colors.sky_top_color.lerp(Color("506a81"),minf(1,delta*0.18))
		world.sky_colors.sky_horizon_color=world.sky_colors.sky_horizon_color.lerp(Color("bea78f"),minf(1,delta*0.18))
		world.environment.fog_light_color=world.environment.fog_light_color.lerp(Color("778992"),minf(1,delta*0.18))
		world.environment.fog_density=move_toward(world.environment.fog_density,0.006,delta*0.0004)
	else:
		var player := world.player.position
		var nearest := battle.nearest_enemy(6)
		var look := player + Vector3(0,1.0,-0.6)
		if not nearest.is_empty():
			var pos: Vector2 = nearest["position"]
			look = look.lerp(global_position+Vector3(pos.x,1.05,pos.y),0.25)
		world.target_look = look
		world.target_camera = player+Vector3(2.5,3.1,5.6).rotated(Vector3.UP,world.yaw)

func _make_opponent(id: int) -> void:
	var npc := TangheCharacter.new();add_child(npc);npc.build("raider");npc.equip_blade();opponents[id] = npc
	var st := SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(9):
		var a := deg_to_rad(-55+i*110.0/9.0);var b := deg_to_rad(-55+(i+1)*110.0/9.0)
		for p in [Vector3.ZERO,Vector3(sin(a)*1.9,0,-cos(a)*1.9),Vector3(sin(b)*1.9,0,-cos(b)*1.9)]: st.add_vertex(p)
	st.generate_normals()
	var material := StandardMaterial3D.new();material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.81,0.42,0.23,0.25);material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA;material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var warning := g.mesh(st.commit(),Vector3.ZERO,material);warning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warnings[id] = warning

func _update_trail(npc: TangheCharacter, id: int, delta: float) -> void:
	if not trail_nodes.has(id):
		var node := MeshInstance3D.new();add_child(node);node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new();material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA;material.albedo_color = Color(0.72,0.80,0.82,0.14);material.cull_mode = BaseMaterial3D.CULL_DISABLED
		node.material_override = material;trail_nodes[id] = node;trail_samples[id] = []
	var samples: Array = trail_samples[id]
	for i in range(samples.size()-1,-1,-1):
		samples[i]["life"] += delta
		if samples[i]["life"] > 0.10: samples.remove_at(i)
	if npc.weapon != null and npc.combat_pose == "strike":
		samples.append({"a":to_local(npc.weapon.global_position),"b":to_local(npc.weapon.to_global(Vector3(0,1.08,0))),"life":0.0})
	var node: MeshInstance3D = trail_nodes[id]
	if samples.size() < 2: node.hide();return
	var st := SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,samples.size()):
		for p in [samples[i-1]["a"],samples[i-1]["b"],samples[i]["b"],samples[i-1]["a"],samples[i]["b"],samples[i]["a"]]: st.add_vertex(p)
	st.generate_normals();node.mesh = st.commit();node.show()

func respond(event: Dictionary) -> void:
	var pos: Vector2 = event["position"]
	var point := Vector3(pos.x,1.05,pos.y)
	var kind: String = event["type"]
	if kind in ["hit","block","parry","hurt","support_hit","barrier_hit","wood_hit"]:
		var wood := kind in ["barrier_hit","wood_hit"]
		if wood: point.y = 0.55
		effects.emit_impact(point,Vector3.UP,0.85 if event.get("heavy",false) or kind == "parry" else 0.35,wood,"wood" if wood else "steel" if kind in ["block","parry"] else "body")
		world.shake = 0 if world.reduced_motion else 0.07 if kind in ["hurt","parry"] else 0.035
	match kind:
		"begin":
			var support_names := {"east":"乡亲们","south":"王福的亲兵","north":"援军"}
			last_caption = support_names[battle.gate]+"搬来了挡板。身后有人，你仍要守住这一处。" if battle.supported else "这一处，先由你挡住。看清刀的起手，再还击。"
		"wounded": last_caption = "有人倒在挡板后！靠近伤者，按住 E 接他下城墙。"
		"rescued": last_caption = "伤者撤下去了。守住最后这一阵。"
		"support_brace": last_caption = "乡亲们：将军，侧面交给我们！" if battle.gate == "east" else "王福的亲兵搬来了支撑木。" if battle.gate == "south" else "援军：挡板补上了！"
		"parry": last_caption = "挡开了。现在还击。"
		"guard_break": last_caption = "气力不足！退开，留一步余地。"
		"victory": last_caption = "海上的船退了。你身后的灯，还亮着。"
	if kind in ["begin","wounded","rescued","support_brace","parry","guard_break","victory"]: caption_time = 4.2

func dawn() -> void:
	dawn_time = 0
	if battle.recovered:
		world.sun.light_color=Color("e9c9a3");world.sun.light_energy=1.05
		world.sky_colors.sky_top_color=Color("506a81");world.sky_colors.sky_horizon_color=Color("bea78f")
		world.environment.fog_light_color=Color("778992");world.environment.fog_density=0.006
	world.actor.moving = false;world.actor.combat_pose = "idle"
	world.target_camera = global_position+Vector3(2.3,2.55,5.8)
	world.target_look = global_position+Vector3(0,0.9,0.1)

func set_paused(value: bool) -> void:
	paused = value
	for actor in [world.actor,defender,helper] + opponents.values():
		if actor == null: continue
		actor.set_process(not value)
		if actor.animation_player != null: actor.animation_player.active = not value
