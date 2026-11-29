extends Node
## Loc (autoload): languages for Bistro Tycoon.
##
## English text is the key; translations live in assets/i18n/<locale>.json (made by
## tools/i18n_zh_cn.py; Traditional Chinese is converted with OpenCC). Controls translate their
## text automatically, and code uses tr() for formatted strings.
## The Chinese fonts (assets/fonts, Noto Sans SC/TC trimmed to the characters the game uses)
## are added as fallbacks to the default font, so English keeps its usual look.
## The language is saved in user://settings.cfg; changing it reloads the scene so every panel
## is rebuilt in the new language.

const LANGUAGES := [["en", "English"], ["zh_CN", "Simplified Chinese"], ["zh_TW", "Traditional Chinese"]]
const SETTINGS_PATH := "user://settings.cfg"

var language := "en"
var _fonts := {}


func _ready() -> void:
	for code in ["zh_CN", "zh_TW"]:
		_load_translation(code)
	_fonts["zh_CN"] = load("res://assets/fonts/NotoSansSC-subset.otf")
	_fonts["zh_TW"] = load("res://assets/fonts/NotoSansTC-subset.otf")
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	apply(str(cfg.get_value("general", "language", default_language())))


## First run: follow the device language (Chinese phones start in Chinese).
static func default_language() -> String:
	var os := OS.get_locale().to_lower()
	if os.begins_with("zh"):
		return "zh_TW" if ("tw" in os or "hk" in os or "mo" in os or "hant" in os) else "zh_CN"
	return "en"


func _load_translation(code: String) -> void:
	var path := "res://assets/i18n/%s.json" % code
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return
	var t := Translation.new()
	t.locale = code
	for k in data:
		t.add_message(k, data[k])
	TranslationServer.add_translation(t)


func apply(code: String) -> void:
	if not LANGUAGES.any(func(l): return l[0] == code):
		code = "en"
	language = code
	TranslationServer.set_locale(code)
	if OS.has_feature("web"):
		# the web loading screen (web/shell.html) reads this to show its text in the same language
		JavaScriptBridge.eval("try { localStorage.setItem('bistro_lang', '%s'); } catch (e) {}" % code)
	# Chinese glyphs come from fallback fonts; the language in use goes first so shared
	# characters get the right regional shapes
	var base: Font = ThemeDB.fallback_font
	if base and _fonts.size() == 2:
		var order: Array[Font] = []
		for c in (["zh_TW", "zh_CN"] if code == "zh_TW" else ["zh_CN", "zh_TW"]):
			order.append(_fonts[c])
		base.fallbacks = order


## Saves the choice; the caller reloads the scene.
func set_language(code: String) -> void:
	apply(code)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("general", "language", language)
	cfg.save(SETTINGS_PATH)


func index_of(code: String) -> int:
	for i in LANGUAGES.size():
		if LANGUAGES[i][0] == code:
			return i
	return 0
