extends Control
## Dibuja la carátula de muOS (640x480) con piezas del juego:
## SP_HANDHELD=1 xvfb-run -s "-screen 0 640x480x24" godot --path . --rendering-driver opengl3 \
##   --resolution 640x480 -f res://tools/muos/art/cover.tscn -- salida.png

const Table3D := preload("res://src/cards/table_3d.gd")
const CARDS := ["QH", "AS", "KD", "AS", "JC", "10H", "7S", "KD", "10H", "QC"]
const UP := [0, 1, 2, 3, 4, 7]


func _ready() -> void:
	Cursor.visible = false
	var host := Control.new()
	host.size = Vector2(640, 480)
	host.position = (Vector2(640, 360) - host.size) / 2
	add_child(host)
	var bg := BattleBackground.new("boss")
	host.add_child(bg)
	bg.size = host.size
	bg.set_resolution(host.size)
	for right in [false, true]:
		var f := Fighter.seat(Cast.BOSSES["hound"] if right else Avatar.current(), right, 2.0)
		f.settle("furious" if right else "smug")
		f.position = Vector2(512 if right else -16, 330)
		host.add_child(f)
	var size := Vector2(48 * 5 + 6 * 4, 64 * 2 + 5)
	var board := Control.new()
	board.size = size
	board.pivot_offset = size / 2
	board.scale = Vector2(1.4, 1.4)
	board.position = Vector2(320, 368) - size / 2
	host.add_child(board)
	var views: Array[CardView] = []
	for i in CARDS.size():
		var v := CardView.from_data(CombatRun.card(CARDS[i]), i in UP)
		v.position = Vector2(i % 5, i / 5) * Vector2(54, 69)
		board.add_child(v)
		views.append(v)
	var table := Table3D.new()
	table.tilt = 1.0
	table.setup(board, views)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/art/logo/sticker/title.png")
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.position = Vector2(roundf(320 - logo.texture.get_width() / 2.0), 0)
	host.add_child(logo)
	await get_tree().create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
