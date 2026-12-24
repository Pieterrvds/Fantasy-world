class_name Sea
extends MeshInstance3D
## De oceaan. Een groot vlak dat met de camera meeschuift.

var material_ := ShaderMaterial.new()


func _ready() -> void:
	var p := PlaneMesh.new()
	p.size = Vector2(24000, 24000)
	mesh = p
	material_.shader = preload("res://shaders/sea.gdshader")
	material_.set_shader_parameter("noise", preload("res://textures/noise.webp"))
	material_.set_shader_parameter("heights", ImageTexture.create_from_image(Island.height_image))
	material_override = material_
	cast_shadow = SHADOW_CASTING_SETTING_OFF
