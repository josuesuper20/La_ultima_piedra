
extends Node

var cordura_actual: int = 10
const CORDURA_MAXIMA: int = 10

var barra: AnimatedSprite2D


func _ready():
	barra = find_child("scordura", true, false) as AnimatedSprite2D

	if barra == null:
		push_error("No se encontro scordura. Revisa donde esta colocado Cordura.gd")
		return

	cordura_actual = 10
	actualizar_cordura()


func perder_cordura(cantidad: int = 1):
	cordura_actual = clampi(cordura_actual - cantidad, 0, CORDURA_MAXIMA)
	actualizar_cordura()


func recuperar_cordura(cantidad: int = 1):
	cordura_actual = clampi(cordura_actual + cantidad, 0, CORDURA_MAXIMA)
	actualizar_cordura()


func actualizar_cordura():
	if barra == null:
		return

	var animacion = "Cordura" if cordura_actual == 0 else "Cordura_" + str(cordura_actual)

	barra.play(animacion)
