extends RefCounted
## Toolbar glyphs use a 24 x 24 grid. The full-colour coin uses the app artwork.
## Canvas transforms, materials and modulates are left untouched.

const COIN := preload("res://assets/milky-icon.png")

static func draw(at: CanvasItem, key: String, center: Vector2, size: float, color: Color) -> void:
	if size <= 0.0 or color.a <= 0.0:
		return
	if key=="coin":
		var bounds:=Rect2(center-Vector2.ONE*size*.5,Vector2.ONE*size)
		at.draw_texture_rect(COIN,bounds,false,Color(1.,1.,1.,color.a))
		return
	var pen := Pen.new()
	pen.canvas = at
	pen.tint = color
	pen.unit = size / 24.0
	pen.width = maxf(1.0, pen.unit * 2.15)
	pen.origin = center - Vector2.ONE * (size * 0.5)
	pen.paint(key)


class Pen:
	var canvas: CanvasItem
	var origin: Vector2
	var unit: float
	var width: float
	var tint: Color

	func _pt(x: float, y: float) -> Vector2:
		return origin + Vector2(x, y) * unit

	func _cap(pos: Vector2, w: float) -> void:
		canvas.draw_circle(pos, w * 0.5, tint, true, -1.0, true)

	func _line(coords: Array, weight := 1.0) -> void:
		var pts := PackedVector2Array()
		for i in range(0, coords.size(), 2):
			pts.push_back(_pt(coords[i], coords[i + 1]))
		var w := width * weight
		canvas.draw_polyline(pts, tint, w, true)
		if pts[0] != pts[-1]:
			_cap(pts[0], w)
			_cap(pts[-1], w)

	func _arc(x: float, y: float, radius: float, start: float, end: float, weight := 1.0) -> void:
		var p := _pt(x, y)
		var r := radius * unit
		var a := deg_to_rad(start)
		var b := deg_to_rad(end)
		var w := width * weight
		canvas.draw_arc(p, r, a, b, maxi(9, ceili(absf(end - start) / 10.0) + 1), tint, w, true)
		if absf(end - start) < 359.9:
			_cap(p + Vector2.from_angle(a) * r, w)
			_cap(p + Vector2.from_angle(b) * r, w)

	func _dot(x: float, y: float, radius: float) -> void:
		canvas.draw_circle(_pt(x, y), unit * radius, tint, true, -1.0, true)

	func _box(x1: float, y1: float, x2: float, y2: float, radius: float, weight := 1.0) -> void:
		var pts := PackedVector2Array()
		var corners := [
			Vector2(x2 - radius, y1 + radius), Vector2(x2 - radius, y2 - radius),
			Vector2(x1 + radius, y2 - radius), Vector2(x1 + radius, y1 + radius)
		]
		for q in 4:
			var corner: Vector2 = corners[q]
			for j in 5:
				var a := (q - 1) * PI * 0.5 + j * PI * 0.125
				pts.push_back(origin + (corner + Vector2.from_angle(a) * radius) * unit)
		pts.push_back(pts[0])
		canvas.draw_polyline(pts, tint, width * weight, true)

	func paint(key: String) -> void:
		match key:
			"print":
				_line([6,8, 6,3, 18,3, 18,8])
				_line([6,17, 4,17, 2.5,15.5, 2.5,10, 4,8, 20,8, 21.5,10, 21.5,15.5, 20,17, 18,17])
				_box(6,14,18,21.5,1.1)
				_dot(17.5,11,1.05)
			"timer":
				_arc(12,13.8,7.8,0,360)
				_line([9,2.4, 15,2.4])
				_line([12,2.5, 12,5.5])
				_line([18,7.8, 20,5.8])
				_line([12,13.8, 15.6,10.1])
				_dot(12,13.8,1.45)
			"book":
				_line([12,6, 8.5,4.5, 2.5,4, 2.5,18.3, 8,18.7, 12,20.2, 16,18.7, 21.5,18.3, 21.5,4, 15.5,4.5, 12,6, 12,20.2])
				_line([5.6,8.6, 8.7,9.1],0.8)
			"shop":
				_line([2.4,9.2, 4.7,3.8, 19.3,3.8, 21.6,9.2])
				for i in 3:
					_arc(5.6 + i * 6.4,9.2,3.2,0,180)
				_line([4.3,12.4, 4.3,20.6, 19.7,20.6, 19.7,12.4])
				_line([10,20.5, 10,15.6, 14,15.6, 14,20.5],0.9)
			"camera":
				_line([4.6,7, 7.5,7, 9.2,4, 14.8,4, 16.5,7, 19.4,7, 21.5,9, 21.5,18, 19.4,20, 4.6,20, 2.5,18, 2.5,9, 4.6,7])
				_arc(12,13,3.8,0,360)
				_dot(18.5,10,1)
			"star":
				var pts := PackedVector2Array()
				for i in 10:
					var a := -PI * 0.5 + PI * 0.2 * i
					var r := 10.1 if i % 2 == 0 else 5.25
					var p := _pt(12,12.4) + Vector2.from_angle(a) * r * unit
					pts.push_back(p)
				for i in 10:
					canvas.draw_line(pts[i],pts[(i+1)%10],tint,width,true)
					_cap(pts[i],width)
			"settings":
				var pts := PackedVector2Array()
				for i in 6:
					var a := i * TAU / 6.0 - PI * 0.5
					for j in [-20.0,-11.0,11.0,20.0]:
						var radius := 7.4 if absf(j) > 15.0 else 9.9
						pts.push_back(_pt(12,12) + Vector2.from_angle(a + deg_to_rad(j)) * radius * unit)
				pts.push_back(pts[0])
				canvas.draw_polyline(pts,tint,width * 0.94,true)
				_arc(12,12,3,0,360)
			"menu":
				for y in [5,12,19]:
					_line([3,y, 21,y])
			"hide":
				_line([12,3, 12,15])
				_line([6.7,10, 12,15.4, 17.3,10])
				_line([3,18, 3,21, 21,21, 21,18])
			"close":
				_line([5,5, 19,19],1.1)
				_line([19,5, 5,19],1.1)
			"left":
				_line([15,4, 7,12, 15,20],1.2)
			"right":
				_line([9,4, 17,12, 9,20],1.2)
			"pause":
				_line([8,5, 8,19],1.7)
				_line([16,5, 16,19],1.7)
			"play":
				var pts := PackedVector2Array([_pt(6,4),_pt(20,12),_pt(6,20)])
				canvas.draw_colored_polygon(pts,tint)
				for i in 3:
					canvas.draw_line(pts[i],pts[(i+1)%3],tint,width * 0.72,true)
					_cap(pts[i],width * 0.72)
			"check":
				_line([3.5,12.2, 9,17.8, 20.5,6.2],1.25)
			"lock":
				_box(4,10,20,21,2.5)
				_arc(12,7,4.5,180,360)
				_line([7.5,7, 7.5,10])
				_line([16.5,7, 16.5,10])
				_line([12,14.4, 12,16.9])
			"plus", "minus":
				_line([4,12, 20,12],1.12)
				if key == "plus":
					_line([12,4, 12,20],1.12)
			"move":
				_line([3,12, 21,12])
				_line([12,3, 12,21])
				_line([6,9, 3,12, 6,15])
				_line([18,9, 21,12, 18,15])
				_line([9,6, 12,3, 15,6])
				_line([9,18, 12,21, 15,18])
			"sound", "silent":
				_line([2.5,9, 6.6,9, 11.6,4.5, 11.6,19.5, 6.6,15, 2.5,15, 2.5,9])
				if key == "sound":
					_arc(12,12,5,-45,45)
					_arc(12,12,9.5,-45,45)
				else:
					_line([16,9, 21.5,15])
					_line([21.5,9, 16,15])
			"copy":
				_box(8,8,21,21,2.5)
				_line([4.5,16, 3,14.5, 3,5, 5,3, 14.5,3, 16,4.5])
			"folder":
				_line([2.5,7, 2.5,5.8, 4.3,4, 9,4, 11.8,7, 19.7,7, 21.5,8.8, 21.5,18, 19.5,20, 4.5,20, 2.5,18, 2.5,7])
				_line([3,10.5, 21,10.5],0.85)
			"exit":
				_line([11,3, 5.5,3, 3,5.5, 3,18.5, 5.5,21, 11,21])
				_line([9,12, 21,12])
				_line([16,7, 21,12, 16,17])
			"clock":
				_arc(12,12,9.5,0,360)
				_line([12,6.5, 12,12, 16,14.5])
			"exact":
				_box(3.2,3.2,20.8,20.8,3)
				_line([8,9.5, 16,9.5])
				_line([8,14.5, 16,14.5])
			"crop":
				_line([2.4,6.5, 17.5,6.5, 17.5,21.6])
				_line([6.5,2.4, 6.5,17.5, 21.6,17.5])
			"shrink":
				_line([3,3, 9,9])
				_line([9,3.5, 9,9, 3.5,9])
				_line([21,21, 15,15])
				_line([15,20.5, 15,15, 20.5,15])
				_line([15.5,3.5, 20.5,3.5, 20.5,8.5],0.84)
				_line([3.5,15.5, 3.5,20.5, 8.5,20.5],0.84)
			"compress":
				_line([3,12, 21,12])
				_line([12,2.5, 12,8])
				_line([8,4.5, 12,8, 16,4.5])
				_line([12,21.5, 12,16])
				_line([8,19.5, 12,16, 16,19.5])
			"color":
				_arc(12,12,9.5,84,360)
				_line([21.5,12, 21,14, 19,15, 15.5,15, 14.4,16.4, 15.1,19.7, 14.4,21, 13,21.45])
				for xy in [Vector2(7.5,9),Vector2(12,6.9),Vector2(16.6,9),Vector2(7.6,14.3)]:
					_dot(xy.x,xy.y,1.5)
			"stretch":
				_line([2.5,4.5, 2.5,19.5],0.88)
				_line([21.5,4.5, 21.5,19.5],0.88)
				_line([6.5,12, 17.5,12])
				_line([9.5,8.5, 6,12, 9.5,15.5])
				_line([14.5,8.5, 18,12, 14.5,15.5])
			"fuse":
				_line([4,20.5, 4,17, 12,10, 20,17, 20,20.5])
				_line([12,10, 12,3])
				_line([7.5,7.5, 12,3, 16.5,7.5])
			"arrow":
				_line([3,12, 21,12])
				_line([14,5, 21,12, 14,19])
			"refresh":
				_arc(12,12,8.5,27,166)
				_arc(12,12,8.5,207,346)
				_line([3.5,19, 3.5,14, 8.5,14])
				_line([20.5,5, 20.5,10, 15.5,10])
