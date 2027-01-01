extends RefCounted
## Frozen 1.12.2 pixel oracle. Only used by the differential tests.
const Buddy=preload("res://scripts/buddy.gd")
static func _alpha_contact(a:Buddy,b:Buddy,cutoff:=INF,vertical:=false)->Vector3:
	# Positive X is the horizontal distance to separate the two touching
	# opaque runs. Y/Z mark a real contact pixel for the impact sparks.
	if not a.collider.intersects(b.collider) or a.alpha==null or b.alpha==null:
		return Vector3.ZERO
	var ca:=a.collider
	var cb:=b.collider
	var ta:=a.to_pixel
	var tb:=b.to_pixel
	if vertical:
		# The same opaque-run test works along screen Y by swapping scan axes.
		ca=Rect2(Vector2(ca.position.y,ca.position.x),Vector2(ca.size.y,ca.size.x))
		cb=Rect2(Vector2(cb.position.y,cb.position.x),Vector2(cb.size.y,cb.size.x))
		ta=Transform2D(ta.y,ta.x,ta.origin)
		tb=Transform2D(tb.y,tb.x,tb.origin)
	var area:=ca.intersection(cb)
	var x0:=ceili(area.position.x-0.5)
	var x1:=ceili(area.end.x-0.5)
	if x1<=x0: return Vector3.ZERO
	var result:=Vector3.ZERO
	var ma:=a.alpha
	var mb:=b.alpha
	var ra:=a.pixel_region
	var rb:=b.pixel_region
	var outer_a:=ceili(ca.end.x-0.5)
	var outer_b:=ceili(cb.position.x-0.5)
	for y in range(ceili(area.position.y-0.5),ceili(area.end.y-0.5)):
		var origin:=Vector2(x0+0.5,y+0.5)
		var pa:=ta*origin
		var pb:=tb*origin
		var x:=x0
		while x<x1:
			if ra.has_point(pa) and ma.get_bit(floori(pa.x),floori(pa.y)) and rb.has_point(pb) and mb.get_bit(floori(pb.x),floori(pb.y)):
				# Search only the two contacting runs. Empty holes and separate
				# limbs are not joined across the transparent part of a row.
				var start:=x
				var sample:=pb-tb.x
				while start>outer_b and rb.has_point(sample) and mb.get_bit(floori(sample.x),floori(sample.y)):
					start-=1
					sample-=tb.x
				var hit_x:=x
				x+=1
				pa+=ta.x
				while x<outer_a and ra.has_point(pa) and ma.get_bit(floori(pa.x),floori(pa.y)):
					x+=1
					pa+=ta.x
				if x-start>result.x:
					result=Vector3(x-start,hit_x+0.5,y+0.5)
					if x-start>=outer_a-outer_b or result.x>=cutoff: return result
				pb=tb*Vector2(x+0.5,y+0.5)
			else:
				x+=1
				pa+=ta.x
				pb+=tb.x
	return result
