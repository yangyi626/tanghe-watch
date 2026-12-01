extends Node3D
## Standalone native capability experiment. No CampaignState reads/writes or campaign actions.
var beat:=TangheCombatBeat.new()
var effects:TangheImpactEffects
var camera:Camera3D
var projectile:MeshInstance3D
var target_root:Node3D
var target_parts:Array[Node3D]=[]
var flash:OmniLight3D
var hero:TangheCharacter
var sound:TangheSoundscape
var caption:Label
var readout:Label
var meter:ProgressBar
var wood:=false
var health:=100.0
var clock:=0.0
var kick:=0.0
var impacts:=0
var paused:=false
const HIT:=Vector3(0,1.5,-3.5)
const START:=Vector3(0,1.25,4.0)

func _ready()->void:
	get_viewport().msaa_3d=Viewport.MSAA_2X
	var geometry:=Node3D.new();add_child(geometry)
	var g:=TangheGeometry.new(geometry)
	g.box(Vector3(0,-0.2,0),Vector3(20,0.4,22),"687678",true)
	for side in [-1,1]:
		g.box(Vector3(side*5.2,1,-4),Vector3(6.4,2,0.7),"617172")
		for x in range(4):g.box(Vector3(side*(2.6+x*1.6),2.25,-4),Vector3(0.95,0.6,0.9),"84928a")
		g.lantern(Vector3(side*3,2.8,-2.9),false)
		g.box(Vector3(side*3,1.35,-2.9),Vector3(0.12,2.7,0.12),"5f4937")
	g.batch()
	var environment:=WorldEnvironment.new();var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR;e.background_color=Color("142839")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("afbecb");e.ambient_light_energy=0.7
	environment.environment=e;add_child(environment)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-44,-27,0);sun.light_color=Color("c4d9e7");sun.light_energy=1.1;sun.shadow_enabled=true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL;sun.directional_shadow_max_distance=25;add_child(sun)
	camera=Camera3D.new();camera.position=Vector3(6.3,3.7,9.8);camera.fov=50;add_child(camera);camera.look_at(Vector3(0,1.0,-1.8));camera.make_current()
	hero=TangheCharacter.new();add_child(hero);hero.build("hero");hero.position=Vector3(0,0,4.8)
	effects=TangheImpactEffects.new();add_child(effects)
	projectile=g.sphere(START,Vector3.ONE*0.18,"ebbc7f",self)
	var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.albedo_color=Color("ffcc8e");projectile.material_override=material;projectile.hide()
	flash=OmniLight3D.new();flash.light_color=Color("f3b472");flash.omni_range=7;flash.position=HIT+Vector3(0,0,1);add_child(flash)
	target_root=Node3D.new();add_child(target_root);_reset_target()
	sound=TangheSoundscape.new();add_child(sound)
	_make_ui();beat.impacted.connect(_impact)
	beat.phase_changed.connect(_phase_changed)

func _make_ui()->void:
	var canvas:=CanvasLayer.new();add_child(canvas)
	var root:=Control.new();root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.mouse_filter=Control.MOUSE_FILTER_IGNORE;canvas.add_child(root)
	var theme:=Theme.new();theme.default_font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf");theme.default_font_size=17;root.theme=theme
	var panel:=VBoxContainer.new();panel.position=Vector2(30,22);root.add_child(panel)
	var title:=Label.new();title.text="战斗能力实验 · 城墙冲击";title.add_theme_font_size_override("font_size",26);title.modulate=Color("dfc9a0");panel.add_child(title)
	var help:=Label.new();help.text="按住空格 / 左键蓄力，松开发射   ·   1 石墙   2 木盾   R 重置   Esc 暂停";panel.add_child(help)
	readout=Label.new();panel.add_child(readout)
	var lower:=VBoxContainer.new();lower.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);lower.offset_left=30;lower.offset_right=-30;lower.offset_top=-100;lower.offset_bottom=-25;root.add_child(lower)
	caption=Label.new();caption.text="短按与蓄满分别击中目标，观察冲击、碎屑和留下的损伤。";lower.add_child(caption)
	meter=ProgressBar.new();meter.show_percentage=false;meter.custom_minimum_size.y=9;lower.add_child(meter)
	var fill:=StyleBoxFlat.new();fill.bg_color=Color("d7b679");meter.add_theme_stylebox_override("fill",fill)
	var credit:=Label.new();credit.text="反馈时序与粒子池参考 Small Magic v2.2.1 · Patch / MIT；原生实验未接入正式五幕。";credit.add_theme_font_size_override("font_size",13);credit.modulate=Color("97a8b3");lower.add_child(credit)

func _reset_target()->void:
	beat.reset();health=100;impacts=0;kick=0
	if effects!=null:effects.clear()
	for node in target_root.get_children():target_root.remove_child(node);node.queue_free()
	target_parts.clear()
	var g:=TangheGeometry.new(target_root)
	if wood:
		for i in range(7):
			var plank:=g.box(HIT+Vector3(-0.84+i*0.28,0,0),Vector3(0.26,2.3,0.16),"74634c")
			target_parts.append(plank)
		for y in [-0.7,0.7]:g.box(HIT+Vector3(0,y,0.1),Vector3(2.5,0.15,0.15),"5f4937")
		for side in [-1,1]:g.box(Vector3(side*1.2,1.3,-3.4),Vector3(0.18,2.6,0.20),"5f4937")
	else:
		for row in range(5):
			for col in range(5):
				var brick:=g.box(HIT+Vector3(-1.12+col*0.56+(0.10 if row%2 else 0),-1.04+row*0.47,0),Vector3(0.53,0.44,0.46),"84928a")
				target_parts.append(brick)
	if projectile!=null:projectile.hide()

func _impact(point:Vector3,power:float)->void:
	impacts+=1
	var damage:float=(22.0+power*85.0)*(1.2 if wood else 1.0)
	health=maxf(0,health-damage)
	effects.emit_impact(point,Vector3.BACK,power,wood)
	var missing:int=int(ceil((100-health)/100*target_parts.size()))
	# Break out from the impact centre; the opening persists until explicitly reset.
	var ordered:=target_parts.duplicate()
	ordered.sort_custom(func(a:Node3D,b:Node3D)->bool:return a.position.distance_squared_to(HIT)<b.position.distance_squared_to(HIT))
	for i in range(missing):ordered[i].hide()
	kick=0.16+power*0.25;flash.light_energy=3+power*5
	hero.gesture=power*0.35
	if sound!=null:sound.cue("impact",lerpf(-12,-2,power));sound.cue("cloth",-10)
	caption.text="木盾裂开，木屑与余尘落下。" if wood else "石墙留下缺口，碎石落地后仍有烟尘。"

func _phase_changed(value:String)->void:
	if caption==null:return
	match value:
		"charge":caption.text="蓄力中 · 松开时发射；按 Esc 取消当前蓄力。"
		"flight":caption.text="释放 · 光迹接近目标。"
		"idle":caption.text="目标已经破开，按 R 复原。" if health<=0 else "可以继续击中目标，或按 R 复原。"

func _input(event:InputEvent)->void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:_reset_target()
			KEY_1:wood=false;_reset_target()
			KEY_2:wood=true;_reset_target()
			KEY_ESCAPE:
				beat.cancel();paused=not paused;caption.text="已暂停 · Esc 继续" if paused else "按住空格或左键蓄力。"
	if paused:return
	if event is InputEventKey and event.keycode==KEY_SPACE and not event.echo:
		if event.pressed and health>0:beat.press(HIT)
		elif not event.pressed:beat.release()
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed and health>0:beat.press(HIT)
		elif not event.pressed:beat.release()

func _notification(what:int)->void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		beat.cancel();paused=true
	elif what==NOTIFICATION_WM_CLOSE_REQUEST:get_tree().quit()

func _process(delta:float)->void:
	if caption==null or paused:return
	clock+=delta;beat.advance(delta)
	effects.advance(delta*beat.world_pace())
	projectile.visible=beat.phase in ["charge","flight"]
	if beat.phase=="charge":
		projectile.position=START;projectile.scale=Vector3.ONE*(0.6+beat.charge*1.8)*(1.0+sin(clock*25)*0.06)
	elif beat.phase=="flight":
		projectile.position=START.lerp(HIT,beat.travel_progress())
		projectile.scale=Vector3(0.8,0.8,2.0)*(0.6+beat.power)
	kick=maxf(0,kick-delta*1.6);flash.light_energy=lerpf(flash.light_energy,0,minf(1,delta*10))
	camera.position=Vector3(6.3,3.7,9.8)+Vector3(sin(clock*57),cos(clock*39)*0.4,0)*kick
	camera.look_at(Vector3(0,1.0,-1.8))
	readout.text="目标：%s  ·  完整度：%d%%  ·  命中：%d  ·  活动粒子：%d / 204" % ["木盾" if wood else "石墙",int(health),impacts,effects.active_count()]
	meter.value=beat.charge*100 if beat.phase=="charge" else 0

func _exit_tree()->void:
	if sound!=null:sound.shutdown()
