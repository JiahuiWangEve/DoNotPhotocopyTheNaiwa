extends RefCounted
## Conservative rejection before exact bitmap contact. Tiny or animated
## atlas frames may always use the original full scan.
const Buddy=preload("res://scripts/buddy.gd")
const BANDS:=16

static func index(mask:BitMap,image:Image)->void:
	if image.get_width()>1024 or image.get_height()>1024 or image.get_height()<BANDS:return
	# Native get_used_rect covers even alpha values below the hit threshold.
	# This computes bounds once per shared source, never per pet or per frame.
	var strips:Array[Rect2]=[]
	for i in BANDS:
		var y:=i*image.get_height()/BANDS
		var h:=(i+1)*image.get_height()/BANDS-y
		var used:=image.get_region(Rect2i(0,y,image.get_width(),h)).get_used_rect()
		if used.has_area():
			used.position.y+=y
			strips.append(Rect2(used))
	mask.set_meta("opaque_bands",strips)

static func _trim(b:Buddy,area:Rect2)->Rect2:
	if not b.alpha.has_meta("opaque_bands"):return area
	var bands:Array[Rect2]=b.alpha.get_meta("opaque_bands")
	var transform:=b.to_pixel.affine_inverse()
	var result:=Rect2()
	for rect in bands:
		# Cover accumulated rounding in the incremental pixel sampler.
		var span:Rect2=(transform*rect).grow(.25)
		if not span.intersects(area):continue
		result=result.merge(span) if result.has_area() else span
	return area.intersection(result)

static func measure(a:Buddy,b:Buddy,cutoff:=INF,vertical:=false)->Vector3:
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
	# Restrict scan lines only. Preserve the first X sample, FP accumulation,
	# limbs, contact depth and first hit ordering of the original test.
	if area.size.y>7. or area.size.x>7.:
		var bounds:=Rect2(area.position.y,area.position.x,area.size.y,area.size.x) if vertical else area
		var trimmed:=_trim(b,bounds)
		if not trimmed.has_area():return Vector3.ZERO
		trimmed=_trim(a,trimmed)
		if not trimmed.has_area():return Vector3.ZERO
		if vertical:
			area.position.y=trimmed.position.x
			area.size.y=trimmed.size.x
			area.end=Vector2(trimmed.end.y,area.end.y)
		else:
			area.position.y=trimmed.position.y
			area.size.y=trimmed.size.y
			area.end=Vector2(trimmed.end.x,area.end.y)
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
