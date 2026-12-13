
extends CharacterBody2D

signal vida_actualizada(vida_actual: int, vida_maxima: int)
signal cordura_actualizada(cordura_actual: float, cordura_maxima: float)

@export var velocidad_cargando: float = 75.0
@export var velocidad_libre: float = 135.0
@export var velocidad_dash: float = 260.0
@export var duracion_dash: float = 0.14

@export var vida_maxima: int = 6
@export var tiempo_invencible: float = 0.6
@export var color_dano_cantuna: Color = Color(1.0, 0.3, 0.3, 0.55)

@export var cordura_maxima: float = 10.0
@export var velocidad_perdida_cordura: float = 1.0
@export var tiempo_perdida_cordura: float = 2.5
@export var distancia_segura_cruz: float = 100.0
@export var recuperacion_cordura: float = 0.5
@export var ruta_cordura: NodePath

@export var duracion_oscurecer: float = 1.1
@export var tiempo_mensaje_alma: float = 1.8

@export var dano_cincel: int = 1
@export var duracion_golpe: float = 0.22
@export var cooldown_cincel: float = 0.25
@export var distancia_cincel: float = 28.0
@export var usar_color_rect_cincel: bool = false

@export var tecla_soltar_cruz: Key = KEY_Q
@export var distancia_soltar_cruz: float = 14.0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var area_cincel: Area2D = $AreaCincel
@onready var visual_cincel: ColorRect = $AreaCincel/ColorRect
@onready var interfaz_cordura = get_node_or_null(ruta_cordura)

var vida: int = 6
var invencible: bool = false
var esta_muerto: bool = false
var en_cinematica: bool = false
var secuencia_muerte_iniciada: bool = false

var lleva_cruz: bool = false
var cruz_actual: Node = null
var cruz_en_suelo: Node = null

var haciendo_dash: bool = false
var tiempo_dash: float = 0.0
var direccion_dash: Vector2 = Vector2.ZERO

var puede_atacar: bool = true
var atacando: bool = false
var direccion_mirada: Vector2 = Vector2.RIGHT

var cordura_actual: float = 10.0
var cordura_activa: bool = false
var tiempo_sin_proteccion: float = 0.0
var esta_iluminado: bool = false

var zonas_recuperacion: int = 0
var tiempo_recuperacion: float = 0.0


func _ready() -> void:
	vida = vida_maxima
	add_to_group("jugador")
	vida_actualizada.emit(vida, vida_maxima)

	_ocultar_pantallas_muerte()

	cordura_actual = cordura_maxima
	cordura_actualizada.emit(cordura_actual, cordura_maxima)

	if area_cincel:
		area_cincel.monitoring = false

	if visual_cincel:
		visual_cincel.visible = false

	_actualizar_cincel_hacia_mouse()
	_reproducir_animacion_segura("quieto")

	if interfaz_cordura:
		interfaz_cordura.actualizar_cordura(int(cordura_actual))


func recoger_cruz(nodo_cruz: Node = null) -> void:
	if lleva_cruz:
		return

	lleva_cruz = true
	cruz_actual = nodo_cruz
	_actualizar_animacion()


func soltar_cruz() -> void:
	if not lleva_cruz:
		return

	lleva_cruz = false

	var posicion_soltar: Vector2 = global_position + direccion_mirada * distancia_soltar_cruz

	if cruz_actual and is_instance_valid(cruz_actual) and cruz_actual.has_method("soltar_en"):
		cruz_en_suelo = cruz_actual
		cruz_actual.soltar_en(posicion_soltar)

	cruz_actual = null
	_actualizar_animacion()


func _resolver_animacion(nombre_base: String) -> String:
	if lleva_cruz and anim and anim.sprite_frames:
		var anim_cruz := "cruz_" + nombre_base

		if anim.sprite_frames.has_animation(anim_cruz):
			return anim_cruz

	return nombre_base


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


func _obtener_nombre_ataque_4_lados() -> String:
	if abs(direccion_mirada.x) > abs(direccion_mirada.y):
		return "attack_right" if direccion_mirada.x >= 0.0 else "attack_left"

	return "attack_down" if direccion_mirada.y >= 0.0 else "attack_up"


func _reproducir_animacion_segura(nombre_anim: String) -> void:
	if not anim or not anim.sprite_frames:
		return

	var anim_final: String = _resolver_animacion(nombre_anim)

	if anim.sprite_frames.has_animation(anim_final):
		if anim.animation != anim_final or not anim.is_playing():
			anim.play(anim_final)


func _physics_process(delta: float) -> void:
	if esta_muerto:
		return

	if en_cinematica:
		velocity = Vector2.ZERO
		haciendo_dash = false
		move_and_slide()
		return

	if not atacando:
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
	if atacando or en_cinematica:
		return

	if not anim:
		return

	if velocity.length() < 1.0:
		_reproducir_animacion_segura("quieto")
		return

	if abs(velocity.x) > abs(velocity.y):
		_reproducir_animacion_segura("walk_right" if velocity.x > 0.0 else "walk_left")
	else:
		_reproducir_animacion_segura("walk_down" if velocity.y > 0.0 else "walk_up")


func _unhandled_input(event: InputEvent) -> void:
	if esta_muerto:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
			var arbol := get_tree()

			if arbol:
				arbol.reload_current_scene()

		return

	if en_cinematica:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == tecla_soltar_cruz and lleva_cruz:
			soltar_cruz()
			return

	if event.is_action_pressed("golpe_cincel") and puede_atacar and not atacando and not lleva_cruz:
		golpear_cincel()


func golpear_cincel() -> void:
	if lleva_cruz or esta_muerto:
		return

	atacando = true
	puede_atacar = false

	_actualizar_cincel_hacia_mouse()

	var anim_ataque: String = _obtener_nombre_ataque_4_lados()
	_reproducir_animacion_segura(anim_ataque)

	if visual_cincel:
		visual_cincel.visible = usar_color_rect_cincel

	if area_cincel:
		area_cincel.monitoring = true

	var tiempo_espera: float = duracion_golpe

	if anim and anim.sprite_frames and anim.sprite_frames.has_animation(anim_ataque):
		var frame_count: int = anim.sprite_frames.get_frame_count(anim_ataque)
		var fps: float = anim.sprite_frames.get_animation_speed(anim_ataque)

		if frame_count > 0 and fps > 0.0:
			tiempo_espera = float(frame_count) / fps

	var arbol := get_tree()

	if not arbol:
		return

	await arbol.create_timer(tiempo_espera).timeout

	if not is_inside_tree() or esta_muerto:
		return

	if area_cincel:
		print("CANTUÑA: comprobando colisiones...")

		var areas_golpeadas = area_cincel.get_overlapping_areas()

		print("Áreas detectadas: ", areas_golpeadas.size())

		for area in areas_golpeadas:
			print("Área encontrada: ", area.name)
			print("¿Es hurtbox_diablo?: ", area.is_in_group("hurtbox_diablo"))

			if area.is_in_group("hurtbox_diablo"):
				var diablo = area.get_parent()

				print("Nodo padre: ", diablo.name)

				if diablo.has_method("recibir_dano"):
					print("¡Aplicando daño!")
					diablo.recibir_dano(dano_cincel)
				else:
					print("ERROR: El padre no tiene recibir_dano().")

		area_cincel.monitoring = false
	if visual_cincel:
		visual_cincel.visible = false

	atacando = false
	_actualizar_animacion()

	await get_tree().create_timer(cooldown_cincel).timeout

	if not is_inside_tree() or esta_muerto:
		return

	puede_atacar = true


# SISTEMA DE VIDA

func recibir_dano(cantidad: int) -> void:
	if esta_muerto or invencible:
		return

	vida = max(vida - cantidad, 0)
	vida_actualizada.emit(vida, vida_maxima)

	print("Cantuña recibió ", cantidad, " de daño. Vida restante: ", vida, "/", vida_maxima)

	if vida <= 0:
		modulate = Color.WHITE
		morir()
		return

	invencible = true
	modulate = color_dano_cantuna

	var arbol := get_tree()

	if arbol:
		await arbol.create_timer(tiempo_invencible).timeout

	if not is_inside_tree():
		return

	if not esta_muerto:
		modulate = Color.WHITE

	invencible = false


func recuperar_vida(cantidad: int) -> void:
	if esta_muerto:
		return

	vida = min(vida + cantidad, vida_maxima)
	vida_actualizada.emit(vida, vida_maxima)

	print("Cantuña recuperó vida: ", vida, "/", vida_maxima)


func aumentar_vida_maxima(cantidad: int) -> void:
	if esta_muerto:
		return

	vida_maxima += cantidad
	vida += cantidad
	vida_actualizada.emit(vida, vida_maxima)

	print("Vida máxima aumentada: ", vida, "/", vida_maxima)


# SISTEMA DE MUERTE

func _buscar_nodo(nombre_nodo: String) -> Node:
	var arbol := get_tree()

	if not arbol:
		return null

	var escena_actual: Node = arbol.current_scene

	if escena_actual:
		var nodo := escena_actual.find_child(nombre_nodo, true, false)

		if nodo:
			return nodo

	return arbol.root.find_child(nombre_nodo, true, false)


func _ocultar_pantallas_muerte() -> void:
	var fondo := _buscar_nodo("FondoNegro") as CanvasItem
	var texto_alma := _buscar_nodo("TextoAlma") as CanvasItem
	var texto_muerte := _buscar_nodo("TextoMuerte") as CanvasItem

	if fondo:
		fondo.visible = false
		fondo.modulate = Color(1.0, 1.0, 1.0, 0.0)

		if fondo is ColorRect:
			(fondo as ColorRect).color = Color.BLACK

	if texto_alma:
		texto_alma.visible = false
		texto_alma.modulate = Color.WHITE

	if texto_muerte:
		texto_muerte.visible = false
		texto_muerte.modulate = Color.WHITE


func _secuencia_muerte() -> void:
	if secuencia_muerte_iniciada:
		return

	secuencia_muerte_iniciada = true

	if not is_inside_tree():
		return

	var fondo := _buscar_nodo("FondoNegro") as CanvasItem
	var texto_alma := _buscar_nodo("TextoAlma") as Label
	var texto_muerte := _buscar_nodo("TextoMuerte") as Label

	if fondo:
		var pantalla_muerte := fondo.get_parent() as CanvasLayer

		if pantalla_muerte:
			pantalla_muerte.layer = 10

		if fondo is ColorRect:
			(fondo as ColorRect).color = Color.BLACK

		fondo.visible = true
		fondo.modulate.a = 0.0

	if texto_alma:
		texto_alma.text = "Perdiste tu alma"
		texto_alma.modulate = Color.WHITE
		texto_alma.visible = true

	if texto_muerte:
		texto_muerte.visible = false

	# OSCURECIMIENTO CON TWEEN
	if fondo:
		var tween := create_tween()
		tween.tween_property(fondo, "modulate:a", 1.0, duracion_oscurecer)
		await tween.finished

	if not is_inside_tree():
		return

	if texto_alma:
		texto_alma.visible = false

	# ESPERA ANTES DEL MENSAJE FINAL
	var arbol := get_tree()

	if not arbol:
		return

	await arbol.create_timer(tiempo_mensaje_alma).timeout

	if not is_inside_tree():
		return

	if texto_muerte:
		if texto_muerte.text.strip_edges() == "":
			texto_muerte.text = "Has muerto - Pulsa R para reintentar"

		texto_muerte.modulate = Color.WHITE
		texto_muerte.visible = true


func morir() -> void:
	if esta_muerto:
		return

	esta_muerto = true
	velocity = Vector2.ZERO
	var pantalla_muerte = get_tree().get_first_node_in_group("pantalla_muerte")

	if pantalla_muerte:
		pantalla_muerte.show()
		pantalla_muerte.layer = 200

	set_physics_process(false)

	if area_cincel:
		area_cincel.monitoring = false
		await get_tree().physics_frame
		print("Áreas detectadas después del golpe: ", area_cincel.get_overlapping_areas().size())

		for area in area_cincel.get_overlapping_areas():
			print("Área: ", area.name, " | Grupo: ", area.is_in_group("hurtbox_diablo"))
	if visual_cincel:
		visual_cincel.visible = false

	_secuencia_muerte()


# SISTEMA DE CORDURA

func activar_cordura() -> void:
	if cordura_activa:
		return

	cordura_activa = true
	print("La cordura de Cantuña ha comenzado a disminuir.")


func _process(delta: float) -> void:
	if esta_muerto or not cordura_activa:
		return

	if zonas_recuperacion > 0:
		tiempo_recuperacion += delta

		if tiempo_recuperacion >= recuperacion_cordura:
			tiempo_recuperacion -= recuperacion_cordura
			cordura_actual = min(cordura_actual + 1.0, cordura_maxima)
			cordura_actualizada.emit(cordura_actual, cordura_maxima)

			if interfaz_cordura:
				interfaz_cordura.actualizar_cordura(int(cordura_actual))

		tiempo_sin_proteccion = 0.0
		return

	if not esta_protegido():
		tiempo_sin_proteccion += delta

		if tiempo_sin_proteccion >= tiempo_perdida_cordura:
			tiempo_sin_proteccion -= tiempo_perdida_cordura
			cordura_actual = max(cordura_actual - 1.0, 0.0)
			cordura_actualizada.emit(cordura_actual, cordura_maxima)

			print("CORDURA ACTUAL: ", cordura_actual)

			if interfaz_cordura:
				interfaz_cordura.actualizar_cordura(int(cordura_actual))

			if cordura_actual <= 0.0:
				morir()
	else:
		tiempo_sin_proteccion = 0.0


func esta_protegido() -> bool:
	if esta_iluminado:
		return true

	if lleva_cruz:
		return true

	if cruz_en_suelo and is_instance_valid(cruz_en_suelo):
		var distancia: float = global_position.distance_to(cruz_en_suelo.global_position)

		if distancia <= distancia_segura_cruz:
			return true

	return false


func entrar_zona_cordura() -> void:
	zonas_recuperacion += 1
	tiempo_recuperacion = 0.0


func salir_zona_cordura() -> void:
	zonas_recuperacion = max(zonas_recuperacion - 1, 0)
	tiempo_recuperacion = 0.0


func protegido_por_cruz_en_suelo() -> bool:
	if cruz_en_suelo and is_instance_valid(cruz_en_suelo):
		var distancia: float = global_position.distance_to(
			cruz_en_suelo.global_position
		)

		return distancia <= distancia_segura_cruz

	return false
