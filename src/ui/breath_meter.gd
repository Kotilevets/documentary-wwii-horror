extends RefCounted
## Identical geometry in hiding and in the silent pause exercise.
## The dot crosses the centre every beat. The band ends exactly where
## PanicSystem stops accepting a quiet release.

const WIDTH := 888.0
const PAPER := Color("f5eddb")
const INK := Color("10181bed")
const ACCENT := Color("a6dfd0")


static func draw_track(canvas: CanvasItem, mid: Vector2, span: float, phase: float, side: float, period: float) -> void:
	var radius := span * 0.5
	var band := radius * sin(PI * PanicSystem.window_for(period) / period)
	canvas.draw_rect(Rect2(mid - Vector2(radius, 2), Vector2(span, 4)), Color("637471"))
	canvas.draw_rect(Rect2(mid - Vector2(band, 9), Vector2(band * 2, 18)), ACCENT)
	var dot := mid + Vector2.RIGHT * side * radius * sin(PI * phase)
	canvas.draw_circle(dot, 10.0, INK, true, -1.0, true)
	canvas.draw_circle(dot, 7.0, PAPER, true, -1.0, true)
