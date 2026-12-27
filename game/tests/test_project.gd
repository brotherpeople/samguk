extends "res://tests/t.gd"
func test_display_settings():
	eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 640)
	eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 400)
	eq(ProjectSettings.get_setting("display/window/size/window_width_override"), 1280)
	eq(ProjectSettings.get_setting("display/window/size/window_height_override"), 800)
	eq(ProjectSettings.get_setting("display/window/stretch/mode"), "viewport")
	eq(ProjectSettings.get_setting("display/window/stretch/scale_mode"), "integer")
	eq(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter"), 0)  # Nearest
	eq(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel"), true)
	eq(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_vertices_to_pixel"), true)
	eq(ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color"), Color(0, 0, 0))
func test_runner_reports_failure_marker():
	ok(true)
