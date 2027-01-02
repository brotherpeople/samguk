extends "res://tests/t.gd"

func test_box_style_by_size():
	var rich := Hud.rich_style(); var thin := Hud.thin_style()
	eq(Hud.box_style(Vector2(120, 80)).region_rect, rich.region_rect)
	eq(Hud.box_style(Vector2(200, 30)).region_rect, thin.region_rect)
	eq(Hud.box_style(Vector2(40, 40)).region_rect, rich.region_rect)
	ok(thin.region_rect != rich.region_rect)

func test_no_view_draws_the_old_window():
	for f in DirAccess.get_files_at("res://view"):
		if f.ends_with(".gd") and f != "hud.gd":
			ok(not FileAccess.get_file_as_string("res://view/" + f).contains("window_style()"), f)
