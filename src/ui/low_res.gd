class_name LowRes
## Dibuja un nodo en un SubViewport a la resolución lógica del juego (no a la
## de la pantalla) y lo escala con filtro "nearest". Para shaders de pantalla
## completa que ya van cuantizados a la rejilla de píxeles del juego: el
## resultado es el mismo, pero con escalado HD en un móvil a 2400x1080 el
## shader corre en ~9 veces menos píxeles.


## Mete `content` (anclado a pantalla completa) en un SubViewport que ocupa
## todo su padre. `shrink` divide además la resolución (2 = la mitad).
static func wrap(content: Control, shrink := 1) -> SubViewportContainer:
	var box := SubViewportContainer.new()
	box.name = "LowRes"
	box.stretch = true
	box.stretch_shrink = shrink
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.gui_disable_input = true
	vp.handle_input_locally = false
	vp.audio_listener_enable_2d = false
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	box.add_child(vp)
	vp.add_child(content)
	return box
