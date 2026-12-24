extends SceneTree
## Fotografeert elke boom voor de verre versie. Uitvoeren met een scherm:
## godot --path . -s tools/shoot_far_plants.gd

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var out := Image.create(8 * 256, 256, true, Image.FORMAT_RGBA8)
	for k: int in Flora.FAR_TILE:
		var vp := SubViewport.new()
		vp.size = Vector2i(512, 512); vp.transparent_bg = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true
		root.add_child(vp)
		var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0, 0, 0, 0)
		e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color.WHITE; e.environment.ambient_light_energy = 0.75
		vp.add_child(e)
		var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-60, 30, 0); l.light_energy = 0.45; vp.add_child(l)
		var m := MeshInstance3D.new(); m.mesh = Plants.build(k); vp.add_child(m)
		var s: Vector2 = Flora.FAR_SIZE[k]
		m.scale = Vector3(1.0 / s.x, 2.0 / s.y, 1.0 / s.x)
		var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = 2.0; c.position = Vector3(0, 1, 30); vp.add_child(c); c.make_current()
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); im.resize(256, 256, Image.INTERPOLATE_LANCZOS); im.fix_alpha_edges()
		out.blit_rect(im, Rect2i(0, 0, 256, 256), Vector2i(Flora.FAR_TILE[k] * 256, 0))
		vp.queue_free()
	out.save_png("res://textures/far_plants.png")
	quit()
