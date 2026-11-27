extends CanvasLayer
## Story card: pauses the game and types out a chapter's text.

signal closed

var title := ""
var body := ""
var button_text := "Continue"
var text_label: Label
var btn: Button
var shown := 0.0

func setup(t: String, b: String, button: String = "Continue") -> void:
	title = t
	body = b
	button_text = button

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.01, 0.03, 0.9)
	bg.size = Vector2(640, 360)
	add_child(bg)
	var root := VBoxContainer.new()
	root.theme = UI.theme()
	root.position = Vector2(90, 36)
	root.size = Vector2(460, 290)
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var t := UI.label(title, 20, UI.GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(t)
	var line := ColorRect.new()
	line.color = Color(0.6, 0.48, 0.28, 0.6)
	line.custom_minimum_size = Vector2(460, 1)
	root.add_child(line)
	text_label = UI.label(body, 11)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(460, 200)
	text_label.visible_characters = 0
	root.add_child(text_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn = UI.button(button_text, _close, 180)
	row.add_child(btn)
	root.add_child(row)
	btn.grab_focus()

func _process(delta: float) -> void:
	shown += delta * 70.0
	text_label.visible_characters = int(shown)

func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if text_label.visible_characters < body.length() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton or event is InputEventScreenTouch):
		if not (event is InputEventMouseButton and btn.get_global_rect().has_point(event.position)):
			shown = body.length()
			get_viewport().set_input_as_handled()

func _close() -> void:
	get_tree().paused = false
	closed.emit()
	queue_free()
