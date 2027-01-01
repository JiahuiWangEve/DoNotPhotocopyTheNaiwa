extends RefCounted
## Stateless drawing primitives. Restore the canvas transform after each call.
static func round_box(canvas:CanvasItem,r: Rect2, color: Color, radius: float) -> void:
	var rad := minf(radius, minf(r.size.x, r.size.y) * 0.5)
	canvas.draw_rect(Rect2(r.position + Vector2(rad, 0), r.size - Vector2(rad * 2, 0)), color)
	canvas.draw_rect(Rect2(r.position + Vector2(0, rad), r.size - Vector2(0, rad * 2)), color)
	for x in [r.position.x + rad, r.end.x - rad]:
		for y in [r.position.y + rad, r.end.y - rad]:
			canvas.draw_circle(Vector2(x, y), rad, color, true, -1.0, true)


static func oval(canvas:CanvasItem,center: Vector2, radius: Vector2, col: Color) -> void:
	canvas.draw_set_transform(center, 0, Vector2(1, radius.y / maxf(0.01, radius.x)))
	canvas.draw_circle(Vector2.ZERO, radius.x, col, true, -1.0, true)
	canvas.draw_set_transform(Vector2.ZERO)


static func star(canvas:CanvasItem,pt: Vector2, r: float, col: Color) -> void:
	if r < 0.65:
		return
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(Vector2.from_angle(PI * i / 4.0) * r * (1.0 if i % 2 == 0 else 0.34))
	canvas.draw_set_transform(pt)
	canvas.draw_colored_polygon(pts, col)
	canvas.draw_set_transform(Vector2.ZERO)
