extends CanvasLayer

var title_root: Control
var credits_root: Control
var death_root: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120
	add_to_group("game_ui")
	_build_ui()

	if Engine.get_meta("skip_title", false):
		# Respawn from Death Screen: start gameplay immediately
		Engine.set_meta("skip_title", false)
		title_root.visible = false
		credits_root.visible = false
		death_root.visible = false
		get_tree().paused = false
	else:
		# First launch or returned to Title Screen
		title_root.visible = true
		credits_root.visible = false
		death_root.visible = false
		get_tree().paused = true


func _build_ui() -> void:
	# ---------- TITLE SCREEN ----------
	title_root = Control.new()
	add_child(title_root)
	title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var title_bg := ColorRect.new()
	title_bg.color = Color(0.05, 0.06, 0.1, 1.0)
	title_root.add_child(title_bg)
	title_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var title_center := VBoxContainer.new()
	title_center.alignment = BoxContainer.ALIGNMENT_CENTER
	title_center.add_theme_constant_override("separation", 24)
	title_root.add_child(title_center)
	title_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var game_title := Label.new()
	game_title.text = "Malpractice"
	game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_title.add_theme_font_size_override("font_size", 72)
	game_title.add_theme_color_override("font_color", Color(0.9, 0.2, 0.2))
	title_center.add_child(game_title)

	var subtitle := Label.new()
	subtitle.text = "He heals. He escapes. He gets revenge."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.modulate = Color(0.8, 0.8, 0.85)
	title_center.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	title_center.add_child(spacer)

	var play_btn := _make_button("PLAY")
	play_btn.pressed.connect(_on_play_pressed)
	title_center.add_child(play_btn)

	var credits_btn := _make_button("CREDITS")
	credits_btn.pressed.connect(_on_credits_pressed)
	title_center.add_child(credits_btn)

	# ---------- CREDITS ----------
	credits_root = Control.new()
	add_child(credits_root)
	credits_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	credits_root.visible = false

	var credits_bg := ColorRect.new()
	credits_bg.color = Color(0.04, 0.04, 0.08, 1.0)
	credits_root.add_child(credits_bg)
	credits_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var credits_center := VBoxContainer.new()
	credits_center.alignment = BoxContainer.ALIGNMENT_CENTER
	credits_center.add_theme_constant_override("separation", 20)
	credits_root.add_child(credits_center)
	credits_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var credits_header := Label.new()
	credits_header.text = "CREDITS"
	credits_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits_header.add_theme_font_size_override("font_size", 56)
	credits_center.add_child(credits_header)

	var credits_text := Label.new()
	credits_text.text = "Isaac Ng\nDavid Huang\n\nIntro to Game Program 26"
	credits_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits_text.add_theme_font_size_override("font_size", 30)
	credits_center.add_child(credits_text)

	var back_btn := _make_button("BACK")
	back_btn.pressed.connect(_on_credits_back_pressed)
	credits_center.add_child(back_btn)

	# ---------- DEATH SCREEN ----------
	death_root = Control.new()
	add_child(death_root)
	death_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	death_root.visible = false

	var death_bg := ColorRect.new()
	death_bg.color = Color(0.12, 0.0, 0.0, 0.88)
	death_root.add_child(death_bg)
	death_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var death_center := VBoxContainer.new()
	death_center.alignment = BoxContainer.ALIGNMENT_CENTER
	death_center.add_theme_constant_override("separation", 20)
	death_root.add_child(death_center)
	death_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var death_title := Label.new()
	death_title.text = "YOU DIED"
	death_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_title.add_theme_font_size_override("font_size", 72)
	death_title.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25))
	death_center.add_child(death_title)

	var death_sub := Label.new()
	death_sub.text = "His body can heal from anything... except that."
	death_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_sub.add_theme_font_size_override("font_size", 22)
	death_sub.modulate = Color(0.85, 0.85, 0.85)
	death_center.add_child(death_sub)

	var death_spacer := Control.new()
	death_spacer.custom_minimum_size = Vector2(0, 20)
	death_center.add_child(death_spacer)

	var respawn_btn := _make_button("RESPAWN")
	respawn_btn.pressed.connect(_on_respawn_pressed)
	death_center.add_child(respawn_btn)

	var title_btn := _make_button("TITLE SCREEN")
	title_btn.pressed.connect(_on_title_screen_pressed)
	death_center.add_child(title_btn)


func _make_button(label_text: String) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(280, 64)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 28)
	return btn


func _on_play_pressed() -> void:
	# Starting a fresh game from the title screen resets dead enemies
	Engine.set_meta("dead_enemies", {})
	Engine.set_meta("preserve_dead_enemies", false)

	title_root.visible = false
	credits_root.visible = false

	var cutscene := get_tree().get_first_node_in_group("intro_cutscene")
	if cutscene != null and cutscene.has_method("start_cutscene"):
		cutscene.start_cutscene()
	else:
		# Cutscene already played or not present
		get_tree().paused = false


func _on_credits_pressed() -> void:
	credits_root.visible = true


func _on_credits_back_pressed() -> void:
	credits_root.visible = false


func show_death_screen() -> void:
	title_root.visible = false
	credits_root.visible = false
	death_root.visible = true
	get_tree().paused = true


func _on_respawn_pressed() -> void:
	Engine.set_meta("skip_title", true)
	Engine.set_meta("skip_cutscene", true)
	Engine.set_meta("preserve_dead_enemies", true)
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_title_screen_pressed() -> void:
	Engine.set_meta("skip_title", false)
	Engine.set_meta("dead_enemies", {})
	Engine.set_meta("preserve_dead_enemies", false)
	get_tree().paused = false
	get_tree().reload_current_scene()
