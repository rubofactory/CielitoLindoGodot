## Port de FreeBannerBehaviour.cs: el rótulo "Lite" del título solo se ve en la versión Lite (Free).
class_name FreeBannerBehaviour
extends Node

var meshRenderer: Label


## Awake + Start
func _ready() -> void:
	meshRenderer = TextMeshUnity.label(get_parent())
	if GameManager.gameLicense == GameManager.GameLicense.Pay:
		meshRenderer.visible = false # meshRenderer.enabled = false
