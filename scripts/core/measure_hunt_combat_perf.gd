extends SceneTree

## Frame time of a real hunting ground fight, and what the fighters and their outline cost.
## W=1920x1080 DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/measure_hunt_combat_perf.gd
func _init(): call_deferred("_run")
func _sample(sec):
	var s=[]; var e=0.0; var g0=Engine.get_physics_frames()
	while e<sec:
		var t=Time.get_ticks_usec(); await process_frame; var d=(Time.get_ticks_usec()-t)/1000.0; s.append(d); e+=d/1000.0
	s.sort(); var n=s.size(); var sum=0.0
	for v in s: sum+=v
	return {"avg":sum/n,"p50":s[n/2],"p95":s[int(n*.95)],"fps":1000.0*n/sum,"n":n}
func _p(tag,r): print("BENCH %-22s avg %.1f ms  p95 %.1f  fps %.1f"%[tag,r.avg,r.p95,r.fps])
func _run():
	var w=OS.get_environment("W"); var sz=Vector2i(1920,1080) if w=="" else Vector2i(int(w.split("x")[0]),int(w.split("x")[1]))
	DisplayServer.window_set_size(sz); root.size=sz
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps=0
	var gs=root.get_node("/root/GameState"); gs.new_game()
	root.get_node("/root/SceneRouter").go_village_hunt("elderwood",true)
	for i in 30: await process_frame
	var c=root.find_children("*","",true,false).filter(func(n): return n.has_method("_spawn_one_enemy"))[0]
	c.combat_speed=1.0
	## keep everyone alive and fighting
	for i in 5:
		if c.get_enemies().size()<8: c._spawn_one_enemy(c._enemy_def_by_id("forest_goblin"),i)
	for a in c.get_allies()+c.get_enemies(): a.hp_max=1e9; a.hp=1e9
	await create_timer(1.5).timeout
	print("PHASE ",c.phase," allies ",c.get_allies().size()," enemies ",c.get_enemies().size()," hit_stop ",c._hit_stop_t)
	var acc={"f":0,"slow":0,"game":0.0}
	var t0=Time.get_ticks_usec()
	var fr=func(): acc.f+=1; acc.slow+=1 if Engine.time_scale<0.9 else 0; acc.game+=root.get_process_delta_time()
	process_frame.connect(fr)
	_p("fight",await _sample(8.0))
	process_frame.disconnect(fr)
	var wall=(Time.get_ticks_usec()-t0)/1e6
	print("BENCH game-time per wall second %.2f, frames in hit-stop %.0f%%"%[acc.game/wall,100.0*acc.slow/acc.f])
	var t=Time.get_ticks_usec()
	for i in 100: c._ui.refresh()
	print("BENCH ui.refresh %.2f ms"%[(Time.get_ticks_usec()-t)/100000.0])
	print("BENCH process %.2f ms physics %.2f ms draws %d"%[Performance.get_monitor(Performance.TIME_PROCESS)*1000,Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	c.set_process(false)
	for a in c.get_allies()+c.get_enemies(): a.set_physics_process(false); a._sprite.pause()
	Engine.time_scale=1.0
	await create_timer(.5).timeout
	_p("frozen",await _sample(3.0))
	for a in c.get_allies()+c.get_enemies(): a._sprite.material=null
	_p("frozen, plain sprites",await _sample(3.0))
	for a in c.get_allies()+c.get_enemies(): a.visible=false
	_p("frozen, no fighters",await _sample(3.0))
	quit()
