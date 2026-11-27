extends CanvasLayer
## Pause menu (Esc / P / Start / touch pause button).

const SettingsPanel := preload("res://scripts/settings_panel.gd")

var box: Control
var settings: Control

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.size = Vector2(640, 360)
	add_child(bg)
	box = VBoxContainer.new()
	box.theme = UI.theme()
	box.position = Vector2(240, 100)
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	box.add_child(UI.label("PAUSED", 20, UI.GOLD))
	box.add_child(UI.button("Resume", toggle))
	box.add_child(UI.button("Settings & Controls", _settings))
	box.add_child(UI.button("Restart chapter", func(): Game.load_game(); Game.goto("res://scenes/level.tscn")))
	box.add_child(UI.button("Main menu", func(): Game.goto("res://scenes/menu.tscn")))

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and settings == null:
		if get_tree().paused and not visible:
			return   # a story card is open
		toggle()
		get_viewport().set_input_as_handled()

func toggle() -> void:
	visible = not visible
	get_tree().paused = visible
	if visible:
		box.get_child(1).grab_focus()

func _settings() -> void:
	box.visible = false
	settings = SettingsPanel.new()
	settings.back.connect(func(): box.visible = true; settings = null; box.get_child(2).grab_focus())
	add_child(settings)
