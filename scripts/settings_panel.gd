extends PanelContainer
## Settings: music & sound volume, and remappable keyboard / Xbox controller bindings.

signal back

var waiting_action := ""
var waiting_pad := false
var waiting_button: Button
var rows := {}

func _ready() -> void:
	theme = UI.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	position = Vector2(40, 16)
	size = Vector2(560, 328)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	v.add_child(UI.label("SETTINGS", 16, UI.GOLD))

	# --- audio
	v.add_child(_slider("Music volume", Game.music_volume, func(x): Game.music_volume = x; Game.apply_volumes()))
	v.add_child(_slider("Sound effects", Game.sfx_volume, func(x): Game.sfx_volume = x; Game.apply_volumes(); Game.play("hit", 0.0, -6)))

	# --- controls
	var head := HBoxContainer.new()
	var a := UI.label("Action", 10, UI.GOLD)
	a.custom_minimum_size.x = 170
	head.add_child(a)
	var k := UI.label("Keyboard / Mouse", 10, UI.GOLD)
	k.custom_minimum_size.x = 170
	head.add_child(k)
	head.add_child(UI.label("Xbox controller", 10, UI.GOLD))
	v.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 170)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 3)
	scroll.add_child(list)
	for action in Game.REBINDABLE:
		var r := HBoxContainer.new()
		var name := UI.label(Game.ACTIONS[action][0], 10)
		name.custom_minimum_size.x = 170
		r.add_child(name)
		var kb := UI.button("", func(): _start_rebind(action, false), 160)
		kb.custom_minimum_size.y = 20
		r.add_child(kb)
		var pb := UI.button("", func(): _start_rebind(action, true), 160)
		pb.custom_minimum_size.y = 20
		r.add_child(pb)
		list.add_child(r)
		rows[action] = [kb, pb]
	_refresh()
	var hint := UI.label("Click a binding, then press the new key or controller button (Esc / Back to cancel).", 9, Color(0.7, 0.7, 0.75))
	v.add_child(hint)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	bottom.add_child(UI.button("Reset to defaults", func(): Game.reset_bindings(); _refresh(), 150))
	var back_btn := UI.button("Back", _close, 120)
	bottom.add_child(back_btn)
	v.add_child(bottom)
	back_btn.grab_focus()

func _slider(text: String, value: float, cb: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := UI.label(text, 11)
	l.custom_minimum_size.x = 170
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(240, 18)
	var pct := UI.label("%d%%" % int(value * 100), 11)
	s.value_changed.connect(func(x): cb.call(x); pct.text = "%d%%" % int(x * 100); Game.save_settings())
	h.add_child(s)
	h.add_child(pct)
	return h

func _refresh() -> void:
	for action in rows:
		rows[action][0].text = Game.binding_label(action, false)
		rows[action][1].text = Game.binding_label(action, true)

func _start_rebind(action: String, pad: bool) -> void:
	waiting_action = action
	waiting_pad = pad
	waiting_button = rows[action][1 if pad else 0]
	waiting_button.text = "Press a button..." if pad else "Press a key..."

func _input(event: InputEvent) -> void:
	if waiting_action == "":
		if event.is_action_pressed("pause") or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B and event.pressed):
			_close()
			get_viewport().set_input_as_handled()
		return
	if not event.is_pressed() or event.is_echo():
		return
	if (event is InputEventKey and event.keycode == KEY_ESCAPE) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_BACK):
		waiting_action = ""
		_refresh()
		get_viewport().set_input_as_handled()
		return
	var is_pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if is_pad != waiting_pad:
		return
	if event is InputEventMouseButton and waiting_button.get_global_rect().has_point(event.position) and event.button_index == MOUSE_BUTTON_LEFT:
		return   # the click that started rebinding
	var code := Game.event_to_code(event)
	if code == "":
		return
	Game.set_binding(waiting_action, waiting_pad, code)
	waiting_action = ""
	_refresh()
	get_viewport().set_input_as_handled()

func _close() -> void:
	Game.save_settings()
	back.emit()
	queue_free()
