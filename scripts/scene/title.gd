extends Control

const CampSave := preload("res://scripts/game/camp_save.gd")
const Campaign := preload("res://scripts/game/campaign.gd")
const Preferences := preload("res://scripts/game/game_preferences.gd")
const Translations := preload("res://scripts/game/game_translations.gd")
const Music := preload("res://scripts/music/game_music.gd")
const GOLD := Color("#f3d8a3")
const TEXT := Color("#e4eadc")

var buttons: VBoxContainer
var settings: VBoxContainer
var new_game: Button
var continue_game: Button
var settings_button: Button
var language: OptionButton
var volume: HSlider
var fullscreen: CheckButton
var notice: Label
var confirmation: ConfirmationDialog


func _ready() -> void:
	get_node("/root/GameMusic").play_region(Music.TITLE)

	var backdrop := TextureRect.new()
	backdrop.texture = preload("res://assets/environment/common/backdrops/ancient_temple.png")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	var tint := ColorRect.new()
	tint.color = Color(0.025, 0.062, 0.065, 0.54)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.073, 0.073, 0.95)
	style.border_color = Color("#8e7751")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 44
	style.content_margin_right = 44
	style.content_margin_top = 30
	style.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 294
	rows.add_theme_constant_override("separation", 12)
	panel.add_child(rows)
	rows.add_child(_label("TITLE_GAME", 40, GOLD))
	rows.add_child(_label("REGION_TEMPLE", 23, TEXT))

	buttons = VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	rows.add_child(buttons)
	new_game = _button(buttons, "TITLE_NEW_GAME", _request_new)
	continue_game = _button(buttons, "TITLE_CONTINUE", _continue)
	_button(buttons, "TRAP_COURSE", _open_trap_course)
	settings_button = _button(buttons, "TITLE_SETTINGS", _open_settings)
	_button(buttons, "TITLE_QUIT", get_tree().quit)
	continue_game.disabled = CampSave.read().is_empty()

	settings = VBoxContainer.new()
	settings.add_theme_constant_override("separation", 10)
	rows.add_child(settings)
	settings.add_child(_label("SETTINGS_MASTER_VOLUME", 17, TEXT))
	volume = HSlider.new()
	volume.min_value = 0
	volume.max_value = 100
	volume.step = 1
	volume.custom_minimum_size.y = 28
	settings.add_child(volume)
	fullscreen = CheckButton.new()
	fullscreen.text = "SETTINGS_FULLSCREEN"
	settings.add_child(fullscreen)
	_add_language_option()
	_button(settings, "UI_BACK", _close_settings)
	settings.hide()

	notice = _label("", 16, GOLD)
	notice.hide()
	rows.add_child(notice)
	confirmation = ConfirmationDialog.new()
	confirmation.title = "TITLE_CONFIRM_NEW"
	confirmation.dialog_text = "TITLE_OVERWRITE_SAVE"
	confirmation.ok_button_text = "TITLE_OVERWRITE_START"
	confirmation.cancel_button_text = "UI_CANCEL"
	add_child(confirmation)
	confirmation.confirmed.connect(_new_game)

	_load_settings()
	volume.value_changed.connect(_apply_settings.unbind(1))
	fullscreen.toggled.connect(_apply_settings.unbind(1))
	new_game.grab_focus()


func _add_language_option() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	settings.add_child(row)
	var caption := _label("TITLE_LANGUAGE", 19, TEXT)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)

	language = OptionButton.new()
	language.name = "Language"
	language.custom_minimum_size.y = 44
	language.add_theme_font_size_override("font_size", 19)
	language.tooltip_text = "TITLE_LANGUAGE"
	row.add_child(language)
	for locale: String in Translations.CATALOGS:
		language.add_item("LANGUAGE_" + locale.to_upper())
		language.set_item_metadata(language.item_count - 1, locale)
		if locale == TranslationServer.get_locale():
			language.select(language.item_count - 1)
	language.item_selected.connect(_select_language)


func _select_language(index: int) -> void:
	var locale: String = language.get_item_metadata(index)
	if Preferences.write_language(locale) != OK:
		var current := Translations.CATALOGS.keys().find(TranslationServer.get_locale())
		language.select(current)
		_show_notice("SETTINGS_SAVE_FAILED")
		return
	TranslationServer.set_locale(locale)


func _unhandled_input(event: InputEvent) -> void:
	if settings.visible and event.is_action_pressed("ui_cancel"):
		_close_settings()
		get_viewport().set_input_as_handled()


func _request_new() -> void:
	if CampSave.read().is_empty():
		_new_game()
	else:
		confirmation.popup_centered()


func _new_game() -> void:
	var state := {"region": Campaign.Region.TEMPLE, "stage": Campaign.INTRO_STAGE}
	if CampSave.write(state) != OK:
		_show_notice("TITLE_CREATE_SAVE_FAILED")
		return
	_start_run(state)


func _continue() -> void:
	var checkpoint := CampSave.read()
	if checkpoint.is_empty():
		continue_game.disabled = true
		_show_notice("TITLE_SAVE_NOT_FOUND")
		new_game.grab_focus()
		return
	_start_run(checkpoint.state)


func _start_run(state: Dictionary) -> void:
	get_tree().set_meta(CampSave.RESTORE_META, state)
	if get_tree().change_scene_to_file(Campaign.scene_path(state)) != OK:
		get_tree().remove_meta(CampSave.RESTORE_META)
		_show_notice("TITLE_LOAD_AREA_FAILED")


func _open_settings() -> void:
	buttons.hide()
	settings.show()
	volume.grab_focus()


func _open_trap_course() -> void:
	get_tree().change_scene_to_file(Campaign.TRAP_COURSE_SCENE)


func _close_settings() -> void:
	settings.hide()
	buttons.show()
	settings_button.grab_focus()


func _load_settings() -> void:
	var file := Preferences.read()
	volume.set_value_no_signal(float(file.get_value("audio", "volume", 100)))
	fullscreen.set_pressed_no_signal(bool(file.get_value("display", "fullscreen", false)))
	Preferences.apply(get_window(), volume.value, fullscreen.button_pressed)


func _apply_settings() -> void:
	Preferences.apply(get_window(), volume.value, fullscreen.button_pressed)
	if Preferences.write(volume.value, fullscreen.button_pressed) != OK:
		_show_notice("SETTINGS_SAVE_FAILED")


func _show_notice(message: String) -> void:
	notice.text = message
	notice.show()


func _label(value: String, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	return label


func _button(parent: VBoxContainer, value: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 44
	button.add_theme_font_size_override("font_size", 19)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
