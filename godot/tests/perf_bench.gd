extends Node
## Mide el tiempo medio por fotograma de varias pantallas, sin límite de FPS.
## Sirve para comparar antes y después de tocar shaders o fondos. Simula un
## móvil (SP_MOBILE=1) a la resolución que se pase:
##   SP_MOBILE=1 xvfb-run -s "-screen 0 2400x1080x24" godot --path godot \
##     --rendering-driver opengl3 --resolution 2400x1080 res://tests/perf_bench.tscn
## (en software los costes de relleno se exageran, pero la proporción vale)
## Variables: BENCH_ONLY=menu (una pantalla), BENCH_SCALING=hd|fill|pixel,
## BENCH_BLOOM=0..1 y BENCH_CRT=0..1, BENCH_SHOT=carpeta (guarda capturas),
## SP_CHEAP_FX=1 (bloom de móvil también en PC).

const SCENES := [
	["menu", "res://scenes/main_menu.tscn"],
	["arcade", "res://scenes/game/game_screen.tscn"],
	["opciones", "res://scenes/options/options.tscn"],
	["coleccion", "res://scenes/collection/collection.tscn"],
]
const WARMUP := 1.5
const MEASURE := 4.0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if OS.has_environment("BENCH_BLOOM"):
		Session.settings["bloom"] = float(OS.get_environment("BENCH_BLOOM"))
		Session.settings["crt"] = float(OS.get_environment("BENCH_CRT"))
		PostFx.refresh()
	if OS.has_environment("BENCH_SCALING"):
		Session.settings["scaling"] = OS.get_environment("BENCH_SCALING")
		Session.apply_settings()
	var only := OS.get_environment("BENCH_ONLY")
	var lines := []
	for s in SCENES:
		if only != "" and s[0] != only:
			continue
		seed(7)
		Session.mode = Session.Mode.ARCADE
		get_tree().change_scene_to_file(s[1])
		await get_tree().create_timer(WARMUP, true, false, true).timeout
		if OS.has_environment("BENCH_SHOT"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OS.get_environment("BENCH_SHOT").path_join(s[0] + ".png"))
		Engine.max_fps = 0
		var frames := 0
		var t0 := Time.get_ticks_usec()
		while Time.get_ticks_usec() - t0 < MEASURE * 1000000.0:
			await get_tree().process_frame
			frames += 1
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 / frames
		lines.append("%-10s %7.2f ms  (%5.1f fps)" % [s[0], ms, 1000.0 / ms])
		print("BENCH ", lines[-1])
	print("BENCH ---- %s, bloom %.2f, crt %.2f" % [get_viewport().get_visible_rect().size, Session.fx("bloom"), Session.fx("crt")])
	get_tree().quit()
