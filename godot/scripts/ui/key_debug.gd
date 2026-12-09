class_name KeyDebug
extends Node2D
## Input check overlay (toggle with F2, port of src/scenes/ui/KeyDebug.ts): lists the keys the OS
## currently reports as held. If a key you are pressing is missing here, the keyboard itself is not
## sending it (key ghosting) — the game never received it.

const NAMES := {"Left": "LEFT", "Right": "RIGHT", "Up": "UP", "Down": "DOWN", "Space": "SPACE"}

var _held: Array[String] = []
var _text: PixelText
var _shown := false


func _ready() -> void:
	_text = PixelText.make("", Vector2(4, Cfg.GAME_HEIGHT - 40), Cfg.pal("gold"))
	_text.visible = false
	add_child(_text)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_held.clear()
		_render()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if event.is_action("key_debug"):
		if k.pressed and not k.echo:
			_shown = not _shown
		_render()
		return
	var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
	var key_name: String = OS.get_keycode_string(code)
	key_name = NAMES.get(key_name, key_name).to_upper()
	if k.pressed:
		if not _held.has(key_name):
			_held.append(key_name)
	else:
		_held.erase(key_name)
	_render()


func _render() -> void:
	_text.visible = _shown
	_text.text = "KEYS (%d): %s" % [_held.size(), " + ".join(_held) if _held.size() else "-"]
