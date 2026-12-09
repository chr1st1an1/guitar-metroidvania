@tool
class_name Glow
extends Node2D
## Filled circle (Phaser's scene.add.circle). Usually drawn with an additive CanvasItemMaterial.
## `color.a` is the fill alpha; the node's modulate.a is the object alpha that beat tweens animate.

@export var radius := 10.0:
	set(v):
		radius = v
		queue_redraw()
@export var color := Color.WHITE:
	set(v):
		color = v
		queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, color)
