extends SceneTree
## Reproducible battlefield stills rendered from this game's authored scene and models.
func _initialize()->void:call_deferred("run")
func run()->void:
	var campaign:=TangheCampaign.new()
	for id in ["volunteer","bring_along","return_stones"]:
		campaign.begin_dialogue()
		while campaign.state["phase"]=="dialogue":campaign.next_line()
		campaign.choose(id);campaign.advance()
	var world:=TangheWorld.new();root.add_child(world);world.build(campaign.current_act(),campaign)
	world.input_enabled=false;world.focused=true
	var views:Array=[
		["coast",Vector3(-12,7,-5),Vector3(0,-2,-29)],
		["impact",Vector3(10,3.5,-3),Vector3(0,0.5,-12)],
		["dawn",Vector3(18,12,2),Vector3(0,-2,28)]]
	DirAccess.make_dir_recursive_absolute("res://assets/battle")
	for view in views:
		world.target_camera=view[1];world.target_look=view[2]
		world.actor.visible=false
		if view[0]=="dawn":world.sun.light_energy=0.8;world.sun.light_color=Color("f2c898")
		await create_timer(0.9).timeout;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://assets/battle/"+view[0]+".png")
	world.queue_free();await process_frame;await process_frame;quit()
