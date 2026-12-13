
extends Area2D

@export var escala_colision: float = 0.65
@export var tamano_minimo: Vector2 = Vector2(8, 8)
@export var tamano_maximo: Vector2 = Vector2(35, 35)

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var colision: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	if not colision.shape is RectangleShape2D:
		push_error("CollisionShape2D necesita un RectangleShape2D")
		return

	sprite.frame_changed.connect(_actualizar_colision)

	_actualizar_colision()


func _actualizar_colision() -> void:
	if not sprite.sprite_frames:
		return

	if not colision.shape is RectangleShape2D:
		return

	var textura: Texture2D = sprite.sprite_frames.get_frame_texture(
		sprite.animation,
		sprite.frame
	)

	if textura == null:
		return

	var tamano: Vector2 = textura.get_size() * sprite.scale.abs()

	tamano *= escala_colision

	# Tamaño mínimo
	tamano.x = max(tamano.x, tamano_minimo.x)
	tamano.y = max(tamano.y, tamano_minimo.y)

	# Límite máximo
	tamano.x = min(tamano.x, tamano_maximo.x)
	tamano.y = min(tamano.y, tamano_maximo.y)

	colision.shape.size = tamano
