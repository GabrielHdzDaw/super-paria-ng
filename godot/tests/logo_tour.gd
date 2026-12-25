extends Control
## Capturas del menú con cada diseño y cada animación del logo.
## Uso: godot --path . res://tests/logo_tour.tscn -- carpeta_de_salida

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://logo"
	DirAccess.make_dir_recursive_absolute(out)
	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	add_child(menu)
	for old in menu.find_children("*", "", true, false):
		if old is Logos.LogoBase:
			old.hide()
	var designs := LogoData.DESIGNS.keys()
	for i in maxi(designs.size(), Logos.MOTIONS.size()):
		var logo := Logos.make(designs[i % designs.size()], i)
		logo.position = Vector2(0, 2)
		add_child(logo)
		for k in 2:
			await get_tree().create_timer(1.6).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%02d_%d.png" % [out, i, k])
		logo.queue_free()
	get_tree().quit()
