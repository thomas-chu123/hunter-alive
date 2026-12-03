extends SceneTree

const Config := preload("res://scripts/game/config_table.gd")
const Campaign := preload("res://scripts/game/campaign.gd")
const Equipment := preload("res://scripts/game/ruin_equipment.gd")
const Level := preload("res://scripts/scene/ruins.gd")
const Preferences := preload("res://scripts/game/game_preferences.gd")
const Translations := preload("res://scripts/game/game_translations.gd")
const GameFont := preload("res://assets/ui/fonts/game_font.tres")

var failures := 0


func _initialize() -> void:
	run_checks.call_deferred()


func run_checks() -> void:
	if "--check-language-restart" in OS.get_cmdline_user_args():
		check(TranslationServer.get_locale() == "ja", "restarting the process loads Japanese")
		check(Preferences.read().get_value("audio", "volume", 0) == 65.0,
			"the audio preference survives alongside the language")
		finish()
		return

	var verify_preferences := "--check-language-save" in OS.get_cmdline_user_args()
	if verify_preferences:
		if Preferences.PATH.begins_with("user://"):
			check(false, "redirect settings.cfg to a scratch file for the save test")
			finish()
			return
		check(TranslationServer.get_locale() == "zh_TW", "a fresh profile defaults to Traditional Chinese")
	change_scene_to_file(Campaign.TITLE_SCENE)
	await scene_changed
	var title := current_scene
	var menu: OptionButton = title.language
	check(not menu.is_visible_in_tree(), "language is hidden on the main menu")
	title.settings_button.pressed.emit()
	check(menu.is_visible_in_tree() and menu.item_count == 4 and not title.buttons.visible,
		"Settings shows all four locale options")
	var source := Config.read("language/zh")
	var placeholders := RegEx.create_from_string(r"%%|%[ds]|%\.\d+f|\{\{[^{}]+\}\}")
	var entry := load(Campaign.ENTRY_SCENE).instantiate() as Level
	root.add_child(entry)
	entry.hide()
	for index in menu.item_count:
		var locale: String = menu.get_item_metadata(index)
		var catalog := Config.read("language/" + Translations.CATALOGS[locale])
		if verify_preferences:
			menu.select(index)
			menu.item_selected.emit(index)
		else:
			TranslationServer.set_locale(locale)
		await process_frame
		check(TranslationServer.get_locale() == locale and root.title == catalog.messages.APP_TITLE,
			locale + " applies at the title screen")
		var title_button: Button = title.new_game
		var button_font := title_button.get_theme_font("font")
		var button_font_size := title_button.get_theme_font_size("font_size")
		var printed_width := button_font.get_string_size(catalog.messages.TITLE_NEW_GAME,
			HORIZONTAL_ALIGNMENT_LEFT, -1, button_font_size).x
		var padding := title_button.get_theme_stylebox("normal").get_minimum_size().x
		check(is_equal_approx(title_button.get_minimum_size().x, printed_width + padding),
			locale + " remeasures the rendered New Game label after translation")
		check_catalog(locale, catalog, source, placeholders)
		check(Equipment.item("linen_hood")[0] == catalog.messages.GEAR_LINEN_HOOD_NAME
			and Equipment.item("linen_hood")[1] == "頭部"
			and Equipment.item("linen_hood")[2] == catalog.messages.GEAR_LINEN_HOOD_DESCRIPTION,
			locale + " translates equipment while preserving its slot ID")
		entry._update_hud()
		check(entry.health_label.text == catalog.messages.HUD_HEALTH % [
			entry.hunter.health, entry.hunter.max_health()]
			and entry.objective_label.text == catalog.messages.ENTRY_OBJECTIVE,
			locale + " renders the localized HUD and forest objective")
		var finn := await Level.NPC_DIALOGUE.get_next_dialogue_line("finn", [entry])
		var lia := await Level.NPC_DIALOGUE.get_next_dialogue_line("lia", [entry])
		var thought := await Level.HUNTER_DIALOGUE.get_next_dialogue_line("awakening", [entry])
		check(finn != null and tr(finn.character, &"dialogue") == catalog.dialogue.NPC_NAME_FINN
			and finn.text == catalog.dialogue.DIALOGUE_FINN_1.replace("{{ soul_balance }}", str(entry.soul_balance))
			and lia != null and lia.responses.size() == 2
			and lia.responses[0].text == catalog.dialogue.DIALOGUE_LIA_2.replace(
				"{{ npc_heal_cost() }}", str(entry.npc_heal_cost()))
			and thought != null and thought.text == catalog.dialogue.DIALOGUE_AWAKENING_1,
			locale + " resolves speaker, dialogue, choices, interpolation, and hunter thoughts")
	var last_locale := TranslationServer.get_locale()
	TranslationServer.set_locale("fr")
	check(tr("TITLE_GAME") == source.messages.TITLE_GAME
		and tr("DIALOGUE_AWAKENING_1", &"dialogue") == source.dialogue.DIALOGUE_AWAKENING_1,
		"Godot falls back to Traditional Chinese for UI and dialogue")
	TranslationServer.set_locale(last_locale)
	entry.free()
	var back := title.settings.get_child(-1) as Button
	back.pressed.emit()
	check(title.buttons.visible and not menu.is_visible_in_tree(),
		"Back returns to the main menu and hides the language option")
	if verify_preferences:
		check(Preferences.write(65.0, false) == OK and Preferences.read_language("") == "ja",
			"changing audio or display settings preserves the selected locale")
	finish()


func check_catalog(locale: String, catalog: Dictionary, source: Dictionary, placeholders: RegEx) -> void:
	var failures_in_catalog: Array[String] = []
	for context in ["messages", "dialogue"]:
		var messages: Dictionary = catalog[context]
		var original: Dictionary = source[context]
		var translation_context := &"dialogue" if context == "dialogue" else &""
		if messages.size() != original.size():
			failures_in_catalog.append(context + " key count")
		for key: String in original:
			var text: String = messages.get(key, "")
			var expected := placeholders.search_all(original[key]).map(func(token): return token.get_string())
			var actual := placeholders.search_all(text).map(func(token): return token.get_string())
			if text.is_empty() or expected != actual or TranslationServer.translate(key, translation_context) != text:
				failures_in_catalog.append(key)
			for character in text:
				var codepoint: int = character.unicode_at(0)
				if codepoint > 32 and not GameFont.has_char(codepoint) and not GameFont.fallbacks.any(
					func(font: Font) -> bool: return font.has_char(codepoint)
				):
					failures_in_catalog.append("%s (U+%04X)" % [key, codepoint])
					break
	check(failures_in_catalog.is_empty(), locale + " catalog keys, formatting tokens, translations and bundled glyphs"
		+ (" " + str(failures_in_catalog) if not failures_in_catalog.is_empty() else ""))


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
	print("%s %s" % ["PASS" if condition else "FAIL", message])


func finish() -> void:
	print("Localization checks finished with %d failures" % failures)
	quit(0 if failures == 0 else 1)
