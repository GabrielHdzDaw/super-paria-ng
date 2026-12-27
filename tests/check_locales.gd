extends SceneTree
## Comprueba los recursos importados y las claves con formato en cada idioma.


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var csv := FileAccess.open("res://i18n/strings.csv", FileAccess.READ)
	var header := csv.get_csv_line()
	var session := root.get_node("Session")
	var failures := 0
	var rows := []
	while not csv.eof_reached():
		var row := csv.get_csv_line()
		if row.size() > 1:
			rows.append(row)
	for family in ["Jersey10", "Silkscreen", "Jersey15"]:
		var font := load("res://assets/fonts/numbers/%s-Regular.ttf" % family) as FontFile
		var missing := ""
		for row in rows:
			for value in row:
				for c in value:
					if c.unicode_at(0) > 127 and not font.has_char(c.unicode_at(0)) and not missing.contains(c):
						missing += c
		if missing:
			print(font.resource_path, " fallback: ", missing)
	for i in range(1, header.size()):
		var locale := header[i]
		session.settings["locale"] = locale
		var resource := load("res://i18n/strings.%s.translation" % locale) as Translation
		TranslationServer.set_locale(locale)
		assert(session.LANGUAGES.has(locale))
		for row in rows:
			if resource.get_message(row[0]) != row[i] or TranslationServer.translate(row[0]) != row[i]:
				if failures < 10:
					print(locale, " [", row[0], "] -> [", TranslationServer.translate(row[0]), "] expected [", row[i], "]")
				failures += 1
		print(locale, ": ", rows.size())
		session.run = RoguelikeRun.new(47)
		session.run.phase = RoguelikeRun.Phase.SHOP
		for scene in ["options/options", "run/run_setup", "avatar/avatar_editor", "collection/collection", "run/hall", "meta/upgrades"]:
			change_scene_to_file("res://scenes/%s.tscn" % scene)
			await scene_changed
			if scene == "options/options":
				current_scene._show(3)
			await process_frame
			await process_frame
			if scene == "options/options":
				var found := false
				for b in current_scene.find_children("*", "Button", true, false):
					if b.text.contains(session.LANGUAGES[locale]):
						found = true
				if not found:
					push_error("Missing language selector: " + locale)
					failures += 1
			for c in current_scene.find_children("*", "PanelContainer", true, false):
				if c.size.x > 640 or c.size.y > 360:
					print(locale, " ", scene, " panel: ", c.size)
					failures += 1
	unload_current_scene()
	root.get_node("Audio").queue_free()
	await create_timer(0.25).timeout
	print("Failures: ", failures)
	quit(1 if failures else 0)
