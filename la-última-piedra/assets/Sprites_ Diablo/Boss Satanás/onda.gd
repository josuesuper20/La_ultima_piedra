
class_name OndaInfernal
extends Area2D

signal onda_terminada

@export var velocidad: float = 280.0
@export var dano: int = 2
@export var distancia_maxima: float = 1600.0
@export var animacion_onda: String = "default"

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var colision: CollisionShape2D = $CollisionShape2D

var direccion: Vector2 = Vector2.RIGHT
var distancia_recorrida: float = 0.0
var activa: bool = false
var jugadores_golpeados: Array[int] = []


func _ready() -> void:
	visible = false
	monitoring = false
	monitorable = false
	colision.disabled = true

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func iniciar(direccion_ataque: Vector2, origen: Vector2) -> void:
	direccion = direccion_ataque.normalized()
	global_position = origen
	distancia_recorrida = 0.0
	jugadores_golpeados.clear()

	if direccion_ataque.x > 0:
		rotation_degrees = 0.0 # Derecha
	elif direccion_ataque.x < 0:
		rotation_degrees = 180.0 # Izquierda
	elif direccion_ataque.y < 0:
		rotation_degrees = -90.0 # Arriba
	elif direccion_ataque.y > 0:
		rotation_degrees = 90.0 # Abajo

	visible = true
	activa = true
	monitoring = true
	monitorable = true
	colision.set_deferred("disabled", false)

	if anim and anim.sprite_frames:
		if anim.sprite_frames.has_animation(animacion_onda):
			anim.play(animacion_onda)
			
func _physics_process(delta: float) -> void:
	if not activa:
		return

	var movimiento: Vector2 = direccion * velocidad * delta

	global_position += movimiento
	distancia_recorrida += movimiento.length()

	if distancia_recorrida >= distancia_maxima:
		terminar()


func _on_body_entered(body: Node2D) -> void:
	if not activa:
		return

	if not body.is_in_group("jugador"):
		return

	var id_jugador: int = body.get_instance_id()

	if jugadores_golpeados.has(id_jugador):
		return

	jugadores_golpeados.append(id_jugador)

	# Solo protege la cruz colocada en el suelo.
	if body.has_method("protegido_por_cruz_en_suelo"):
		if body.protegido_por_cruz_en_suelo():
			print("¡Cantuña bloqueó la Onda Infernal con la cruz!")
			return

	if body.has_method("recibir_dano"):
		body.recibir_dano(dano)
		print("¡La Onda Infernal alcanzó a Cantuña!")


func terminar() -> void:
	if not activa:
		return

	activa = false
	monitoring = false
	monitorable = false

	colision.set_deferred("disabled", true)
	visible = false

	if anim:
		anim.stop()

	onda_terminada.emit()
