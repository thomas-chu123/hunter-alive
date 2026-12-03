extends Node

const Config := preload("res://scripts/game/config_table.gd")
const Preferences := preload("res://scripts/game/game_preferences.gd")

const DEFAULT_LOCALE := "zh_TW"
const CATALOGS := {
	"zh_TW": "zh",
	"zh_CN": "cn",
	"en": "en",
	"ja": "jp",
}


func _enter_tree() -> void:
	for locale: String in CATALOGS:
		var translation := Translation.new()
		translation.locale = locale
		var catalog := Config.read("language/" + CATALOGS[locale])
		var messages: Dictionary = catalog.get("messages", {})
		for key: String in messages:
			translation.add_message(key, messages[key])
		var dialogue: Dictionary = catalog.get("dialogue", {})
		for key: String in dialogue:
			translation.add_message(key, dialogue[key], &"dialogue")
		TranslationServer.add_translation(translation)

	var saved_locale := Preferences.read_language(DEFAULT_LOCALE)
	TranslationServer.set_locale(saved_locale if CATALOGS.has(saved_locale) else DEFAULT_LOCALE)
	_update_window_title()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_inside_tree():
		_update_window_title()


func _update_window_title() -> void:
	get_window().title = tr("APP_TITLE")
