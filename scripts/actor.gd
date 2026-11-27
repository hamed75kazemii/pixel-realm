class_name Actor
extends CharacterBody2D
## Shared base for the hero and monsters: HP, facing, LPC animation, knockback, hit flash.

signal died(actor: Actor)

var max_hp := 10.0
var hp := 10.0
var facing := Vector2.DOWN
var dir := 2                 # LPC row: 0 up, 1 left, 2 down, 3 right
var knock := Vector2.ZERO
var dead := false
var sprite: AnimatedSprite2D
var shadow: Sprite2D
var body_height := 22.0      # where hits / numbers appear

func setup_sprite(frames: SpriteFrames, shadow_scale: Vector2 = Vector2(0.9, 0.45)) -> void:
	shadow = Sprite2D.new()
	shadow.texture = Game.shadow_tex
	shadow.scale = shadow_scale
	shadow.z_index = -1
	add_child(shadow)
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.offset = Vector2(0, -28)   # feet of the 64px LPC body sit at the node origin
	add_child(sprite)

func set_facing(v: Vector2) -> void:
	if v.length() < 0.1:
		return
	facing = v.normalized()
	if abs(v.x) > abs(v.y) * 0.9:
		dir = 3 if v.x > 0 else 1
	else:
		dir = 2 if v.y > 0 else 0

func dir_vector() -> Vector2:
	return [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT][dir]

func anim_name(a: String) -> String:
	return "%s_%d" % [a, dir]

func play(a: String, restart: bool = false) -> void:
	var n := anim_name(a)
	if restart or sprite.animation != n:
		sprite.play(n)
	elif not sprite.is_playing():
		sprite.play(n)

func current_anim() -> String:
	return String(sprite.animation).rsplit("_", true, 1)[0]

func center() -> Vector2:
	return global_position + Vector2(0, -body_height * 0.6)

func flash(color: Color = Color(3.5, 3.5, 3.5)) -> void:
	sprite.modulate = color
	var tw := create_tween()
	tw.tween_property(sprite, "modulate", base_modulate(), 0.14)

func base_modulate() -> Color:
	return Color.WHITE

func apply_knock(delta: float) -> void:
	knock = knock.move_toward(Vector2.ZERO, 1100.0 * delta)

## info: {damage, from, knock, heavy, source, stagger}
func receive_hit(_info: Dictionary) -> void:
	pass
