extends Control

var wind := 0.0
var rain := 0.0
var snow := 0.0
var flash := 0.0
var elapsed := 0.0

func _draw() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.14, 0.20, rain * 0.18))
	for kind in 3:
		var intensity: float = [wind, rain, snow][kind]
		var count := int(minf(650, size.x * size.y / 1600) * intensity)
		for i in count:
			var speed: float = [32, 475, 58][kind]
			var x := fposmod(i * 173.37 + elapsed * wind * 170 + sin(i + elapsed) * (9 if kind == 2 else 0), size.x)
			var y := fposmod(i * 117.91 + elapsed * speed * (0.8 + fmod(i * 0.13, 0.4)), size.y)
			var point := Vector2(x, y)
			if kind == 2:
				draw_circle(point, 1.4, Color(0.92, 0.96, 1, 0.84))
			elif kind == 1:
				draw_line(point, point + Vector2(wind * 5, 12), Color(0.68, 0.83, 1, 0.60))
			else:
				draw_line(point, point + Vector2(10, 2), Color(0.87, 0.92, 1, 0.15))
	if flash > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.89, 0.94, 1, flash))
