extends SceneTree
var passed:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(name:String,value:bool)->void:
	if value:passed+=1
	else:failed+=1;printerr("FAIL: ",name)
func run()->void:
	var c:=TangheCampaign.new();c.state["act_index"]=2;c.state["phase"]="decision"
	check("return choice creates performed work",c.choose("return_stones") and c.state["phase"]=="work")
	check("choice alone does not award the stone",not "stone_fragment" in c.state["memories"] and not c.advance())
	var work:=TangheCommunityWork.new();work.configure("return_stones")
	for i in range(100):work.advance(1.0/60.0,Vector2.ZERO,true)
	check("distant key hold cannot take a stone",work.step==0 and work.progress==0)
	for i in range(40):work.advance(1.0/60.0,work.goal(),true)
	var progress:float=work.progress;work.advance(0.2,work.goal(),false)
	check("releasing interaction loses unfinished progress",work.progress<progress)
	for i in range(80):work.advance(1.0/60.0,work.goal(),true)
	check("pickup changes carrying state",work.step==1 and work.carrying())
	c.state["work_task"]=work.checkpoint()
	var restored:=TangheCampaign.new()
	check("carrying checkpoint persists",restored.restore(JSON.parse_string(JSON.stringify(c.state))) and restored.state["work_task"]["step"]==1)
	var resumed:=TangheCommunityWork.new();resumed.configure("return_stones",restored.state["work_task"])
	check("restored work keeps the same delivery",resumed.carrying() and resumed.goal()==Vector2(3,2))
	for i in range(80):resumed.advance(1.0/60.0,resumed.goal(),true)
	check("placing the stone completes work once",c.finish_community_work(resumed) and not c.finish_community_work(resumed))
	check("completed action awards one tangible memory",c.state["memories"].count("stone_fragment")==1 and c.advance())
	check("completed work can restore after changing act",restored.restore(JSON.parse_string(JSON.stringify(c.state))))
	var bad:=c.state.duplicate(true);bad["work_task"]["step"]=0.5
	check("fractional task step rejected",not restored.restore(bad))
	bad=c.state.duplicate(true);bad["work_task"]["choice"]="promise_later"
	check("task identity mismatch rejected",not restored.restore(bad))
	var listener:=TangheCommunityWork.new();listener.configure("listen")
	for i in range(150):listener.advance(1.0/60.0,listener.goal(),true,false)
	check("unfinished speech cannot become a heard step",listener.step==0 and listener.progress<1)
	for step in range(3):
		for i in range(97):listener.advance(1.0/60.0,listener.goal(),true)
	check("listening visits all three places",listener.status=="complete" and listener.step==3)
	var old:=TangheCampaign.new().state.duplicate(true);old["schema"]=3;old.erase("work_task")
	check("combat-era save migrates without a phantom task",restored.restore(old) and restored.state["work_task"].is_empty())
	print("TangHe community: %d passed, %d failed" % [passed,failed]);quit(0 if failed==0 else 1)
