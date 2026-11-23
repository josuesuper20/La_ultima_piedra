extends CharacterBody2D

@export var vida_maxima: int = 10
@export var velocidad_persecucion: float = 85.0
@export var distancia_ataque: float = 32.0
@export var dano_ataque: int = 1
@export var cooldown_ataque: float = 1.0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var rango_vision: Area2D = $RangoVision
@onready var zona_ataque: Area2D = $ZonaAtaque

var vida: int = 10
var objetivo: Node2D = null
var puede_atacar: bool = true

func _ready() -> void:
	vida = vida_maxima
	if anim and anim.sprite_frames and anim.sprite_frames.has_animation("idle"):
		anim.play("idle")
	if rango_vision:
		rango_vision.body_entered.connect(_on_rango_vision_body_entered)
		rango_vision.body_exited.connect(_on_rango_vision_body_exited)

func _physics_process(_delta: float) -> void:
	if vida <= 0:
		return

	if objetivo == null or not is_instance_valid(objetivo):
		velocity = Vector2.ZERO
		move_and_slide()
		if anim and anim.sprite_frames and anim.sprite_frames.has_animation("idle"):
			anim.play("idle")
		return

	var hacia_objetivo: Vector2 = objetivo.global_position - global_position
	var distancia: float = hacia_objetivo.length()

	if distancia > distancia_ataque:
		velocity = hacia_objetivo.normalized() * velocidad_persecucion
		move_and_slide()
		if anim and anim.sprite_frames and anim.sprite_frames.has_animation("walk"):
			anim.play("walk")
	else:
		velocity = Vector2.ZERO
		move_and_slide()
		if anim and anim.sprite_frames and anim.sprite_frames.has_animation("idle"):
			anim.play("idle")
		if puede_atacar:
			_atacar()

func _on_rango_vision_body_entered(body: Node2D) -> void:
	if body == self:
		return
	if body.name == "Cantuna" or body.is_in_group("jugador"):
		objetivo = body

func _on_rango_vision_body_exited(body: Node2D) -> void:
	if body == objetivo:
		objetivo = null

func _atacar() -> void:
	puede_atacar = false

	if zona_ataque:
		for cuerpo in zona_ataque.get_overlapping_bodies():
			if cuerpo == objetivo and cuerpo.has_method("recibir_dano"):
				cuerpo.recibir_dano(dano_ataque)

	await get_tree().create_timer(cooldown_ataque).timeout
	puede_atacar = true

func recibir_dano(cantidad: int) -> void:
	vida -= cantidad
	print("Diablo recibió ", cantidad, " de daño. Vida restante: ", vida)
	if vida <= 0:
		morir()

func morir() -> void:
	queue_free()
