extends Node2D
## Coin or potion on the ground. Coins are pulled toward the hero when close.

var id := "coin"
var popped := false
var sprite: Sprite2D
var player: Node2D
var vel := Vector2.ZERO
var ready_t := 0.0
var bob := 0.0

func setup(item_id: String, pop: bool) -> void:
	id = item_id
	popped = pop

func _ready() -> void:
	add_to_group("pickup")
	var sh := Sprite2D.new()
	sh.texture = Game.shadow_tex
	sh.scale = Vector2(0.35, 0.18)
	add_child(sh)
	sprite = Sprite2D.new()
	sprite.texture = Game.icon(id)
	sprite.offset = Vector2(0, -sprite.texture.get_height() / 2.0 - 2)
	add_child(sprite)
	if id != "coin":
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		var g := Sprite2D.new()
		g.texture = Game.glow_tex
		g.material = add
		g.modulate = Spells.color(id) * Color(1, 1, 1, 0.5)
		g.scale = Vector2(0.55, 0.55)
		g.position = Vector2(0, -12)
		g.z_index = -1
		add_child(g)
	bob = randf() * TAU
	if popped:
		vel = Vector2.from_angle(randf() * TAU) * randf_range(40, 90)
		ready_t = 0.35
		sprite.position.y = -6
		var tw := create_tween()
		tw.tween_property(sprite, "position:y", -16.0, 0.15).set_ease(Tween.EASE_OUT)
		tw.tween_property(sprite, "position:y", 0.0, 0.2).set_ease(Tween.EASE_IN)

func _physics_process(delta: float) -> void:
	position += vel * delta
	vel = vel.move_toward(Vector2.ZERO, 260.0 * delta)
	if ready_t > 0.0:
		ready_t -= delta
		return
	bob += delta * 3.0
	sprite.position.y = sin(bob) * 1.5
	if player == null:
		var ps := get_tree().get_nodes_in_group("player")
		if ps.is_empty():
			return
		player = ps[0]
	if player.dead:
		return
	var d := global_position.distance_to(player.global_position)
	if id == "coin" and d < 56.0:
		position += (player.global_position - global_position).normalized() * 220.0 * delta
	if d < 14.0:
		Game.add_item(id)
		if id != "coin":
			Fx.text(global_position + Vector2(0, -20), Game.SPELLS[id]["name"], Spells.color(id))
		queue_free()
