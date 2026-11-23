extends CharacterBody2D

@export var velocidad_cargando: float = 75.0
@export var velocidad_libre: float = 135.0
@export var velocidad_dash: float = 260.0
@export var duracion_dash: float = 0.14

@export var vida_maxima: int = 6
@export var tiempo_invencible: float = 0.6

@export var duracion_oscurecer: float = 1.1
@export var tiempo_mensaje_alma: float = 1.8

@export var dano_cincel: int = 1
@export var duracion_golpe: float = 0.14
@export var cooldown_cincel: float = 0.30
@export var distancia_cincel: float = 28.0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var area_cincel: Area2D = $AreaCincel
@onready var visual_cincel: ColorRect = $AreaCincel/ColorRect

var vida: int = 6
var invencible: bool = false
var esta_muerto: bool = false

var lleva_cruz: bool = true
var haciendo_dash: bool = false
var tiempo_dash: float = 0.0
var direccion_dash: Vector2 = Vector2.ZERO

var puede_atacar: bool = true
var atacando: bool = false
var direccion_mirada: Vector2 = Vector2.RIGHT

func _ready() -> void:
	vida = vida_maxima
	add_to_group("jugador")
	_ocultar_pantallas_muerte()
	if area_cincel:
		area_cincel.monitoring = false
	if visual_cincel:
		visual_cincel.visible = false
	_actualizar_cincel_hacia_mouse()

func _obtener_direccion_wasd() -> Vector2:
	var x: float = 0.0
	var y: float = 0.0

	if Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"):
		x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"):
		x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"):
		y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_action_pressed("ui_down"):
		y += 1.0

	var dir := Vector2(x, y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	return dir

func _actualizar_cincel_hacia_mouse() -> void:
	var mouse_pos: Vector2 = get_global_mouse_position()
	var hacia_mouse: Vector2 = mouse_pos - global_position
	if hacia_mouse.length() > 0.001:
		direccion_mirada = hacia_mouse.normalized()
	if area_cincel:
		area_cincel.position = direccion_mirada * distancia_cincel
		area_cincel.rotation = direccion_mirada.angle()

func _physics_process(delta: float) -> void:
	if esta_muerto:
		return

	_actualizar_cincel_hacia_mouse()

	if haciendo_dash:
		velocity = direccion_dash * velocidad_dash
		tiempo_dash -= delta
		if tiempo_dash <= 0.0:
			haciendo_dash = false
		move_and_slide()
		_actualizar_animacion()
		return

	var direccion: Vector2 = _obtener_direccion_wasd()
	var velocidad_actual: float = velocidad_cargando if lleva_cruz else velocidad_libre

	if Input.is_key_pressed(KEY_SHIFT) and direccion != Vector2.ZERO:
		haciendo_dash = true
		tiempo_dash = duracion_dash
		direccion_dash = direccion.normalized()
		_actualizar_animacion()
		return

	velocity = direccion * velocidad_actual
	move_and_slide()
	_actualizar_animacion()

func _actualizar_animacion() -> void:
	if not anim:
		return
	if velocity.length() < 1.0:
		anim.play("quieto")
		return

	if abs(velocity.x) > abs(velocity.y):
		anim.play("walk_right" if velocity.x > 0.0 else "walk_left")
	else:
		anim.play("walk_down" if velocity.y > 0.0 else "walk_up")

func _unhandled_input(event: InputEvent) -> void:
	if esta_muerto:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
			get_tree().reload_current_scene()
		return

	if event.is_action_pressed("golpe_cincel") and puede_atacar and not atacando:
		golpear_cincel()

func golpear_cincel() -> void:
	atacando = true
	puede_atacar = false

	_actualizar_cincel_hacia_mouse()

	if visual_cincel:
		visual_cincel.visible = true
	if area_cincel:
		area_cincel.monitoring = true

	await get_tree().create_timer(duracion_golpe).timeout

	if area_cincel:
		for cuerpo in area_cincel.get_overlapping_bodies():
			if cuerpo != self and cuerpo.has_method("recibir_dano"):
				cuerpo.recibir_dano(dano_cincel)
		area_cincel.monitoring = false

	if visual_cincel:
		visual_cincel.visible = false

	atacando = false
	await get_tree().create_timer(cooldown_cincel).timeout
	puede_atacar = true

func recibir_dano(cantidad: int) -> void:
	if esta_muerto or invencible:
		return

	vida = max(vida - cantidad, 0)
	print("Cantuña recibió ", cantidad, " de daño. Vida restante: ", vida, "/", vida_maxima)

	if vida <= 0:
		morir()
		return

	invencible = true
	modulate = Color(1.0, 0.45, 0.45, 1.0)
	await get_tree().create_timer(tiempo_invencible).timeout
	modulate = Color(1.0, 1.0, 1.0, 1.0)
	invencible = false

func _buscar_nodo(nombre_nodo: String) -> Node:
	var escena_actual: Node = get_tree().current_scene
	if escena_actual:
		var nodo := escena_actual.find_child(nombre_nodo, true, false)
		if nodo:
			return nodo
	return get_tree().root.find_child(nombre_nodo, true, false)

func _ocultar_pantallas_muerte() -> void:
	var fondo := _buscar_nodo("FondoNegro") as CanvasItem
	var texto_alma := _buscar_nodo("TextoAlma") as CanvasItem
	var texto_muerte := _buscar_nodo("TextoMuerte") as CanvasItem

	if fondo:
		fondo.visible = false
		fondo.modulate = Color(1.0, 1.0, 1.0, 0.0)
		if fondo is ColorRect:
			(fondo as ColorRect).color = Color(0.0, 0.0, 0.0, 1.0)
	if texto_alma:
		texto_alma.visible = false
		texto_alma.modulate = Color(1.0, 1.0, 1.0, 1.0)
	if texto_muerte:
		texto_muerte.visible = false
		texto_muerte.modulate = Color(1.0, 1.0, 1.0, 1.0)

func _secuencia_muerte() -> void:
	var fondo := _buscar_nodo("FondoNegro") as CanvasItem
	var texto_alma := _buscar_nodo("TextoAlma") as Label
	var texto_muerte := _buscar_nodo("TextoMuerte") as Label

	if fondo:
		if fondo is ColorRect:
			(fondo as ColorRect).color = Color(0.0, 0.0, 0.0, 1.0)
		fondo.visible = true
		fondo.modulate = Color(1.0, 1.0, 1.0, 0.0)

	if texto_alma:
		texto_alma.text = "Perdiste tu alma"
		texto_alma.modulate = Color(1.0, 1.0, 1.0, 1.0)
		texto_alma.visible = true

	if texto_muerte:
		texto_muerte.visible = false

	var tiempo_transcurrido: float = 0.0
	while tiempo_transcurrido < duracion_oscurecer:
		await get_tree().process_frame
		tiempo_transcurrido += get_process_delta_time()
		var progreso: float = clamp(tiempo_transcurrido / duracion_oscurecer, 0.0, 1.0)
		if fondo:
			fondo.modulate.a = progreso

	if fondo:
		fondo.modulate.a = 1.0

	await get_tree().create_timer(tiempo_mensaje_alma).timeout

	if texto_alma:
		texto_alma.visible = false

	if texto_muerte:
		if texto_muerte.text.strip_edges() == "":
			texto_muerte.text = "Has muerto - Pulsa R para reintentar"
		texto_muerte.modulate = Color(1.0, 1.0, 1.0, 1.0)
		texto_muerte.visible = true

func morir() -> void:
	if esta_muerto:
		return
	esta_muerto = true
	velocity = Vector2.ZERO
	print("Cantuña ha caído.")
	set_physics_process(false)
	_secuencia_muerte()
