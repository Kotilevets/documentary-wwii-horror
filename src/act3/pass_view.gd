class_name PassView
extends Control
## A pass drawn as a clean "scan": paper, the printed form shown only as
## grey lines (the real form's wording is a document the author enters),
## the handwritten fields (number, date, route) and the stamp.

const PAPER := Color(0.9, 0.88, 0.82)
const PRINT := Color(0.62, 0.6, 0.56)
const INK := Color(0.1, 0.1, 0.12)
const STAMP := Color(0.25, 0.25, 0.3, 0.85)

enum Detail { WHOLE, STAMP_MARK, DATE, ROUTE }

var detail := Detail.WHOLE:
	set(value):
		detail = value
		queue_redraw()

var pass_data: Dictionary = {}:
	set(v):
		pass_data = v
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, PAPER)
	draw_rect(r, PRINT, false, 2.0)
	if pass_data.is_empty():
		return
	var font := get_theme_default_font()
	var w := size.x
	var h := size.y
	var date := "до " + PassRules.human_date(str(pass_data.get("valid_until", "")))
	var route := " — ".join(pass_data.get("route", []))
	var cx := w * (0.75 if pass_data.get("stamp_side") == "right" else 0.25)
	if detail == Detail.WHOLE:
		for i in 5:
			var y := h * (0.12 + i * 0.07)
			draw_line(Vector2(w * 0.1, y), Vector2(w * (0.9 - 0.1 * (i % 2)), y), PRINT, 3.0)
	else:
		# Magnify over the blank rules. Keep the original in place, including
		# the stamp's side, and use identical framing for both papers.
		var lens := Rect2(w * 0.045, h * 0.045, w * 0.91, h * 0.385)
		draw_rect(lens, Color(0.965, 0.95, 0.9))
		draw_rect(lens, PRINT, false, 1.5)
		if detail == Detail.STAMP_MARK:
			_stamp(Vector2(cx, lens.get_center().y), h * 0.155, 1.5)
			draw_line(Vector2(w / 2, lens.position.y + 12), Vector2(w / 2, lens.end.y - 12), PRINT, 1.5)
		else:
			var value := date if detail == Detail.DATE else route
			var zoom := int(h * 0.12)
			var space := lens.size.x - 26.0
			while zoom > 20 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, zoom).x > space:
				zoom -= 1
			var base := lens.get_center().y + (font.get_ascent(zoom) - font.get_descent(zoom)) / 2.0
			draw_string(font, Vector2(lens.position.x + 13, base), value, HORIZONTAL_ALIGNMENT_CENTER, space, zoom, INK)
		var focus := Rect2(w * 0.06, h * (0.58 if detail == Detail.DATE else 0.68), w * 0.88, h * 0.092)
		if detail == Detail.STAMP_MARK:
			focus = Rect2(cx - h * 0.102, h * 0.768, h * 0.204, h * 0.204)
		draw_rect(focus, Color(0.965, 0.95, 0.9))
		draw_rect(focus, STAMP, false, 1.5)
	# Handwritten fields.
	var fs := int(h * 0.06)
	draw_string(font, Vector2(w * 0.1, h * 0.55), str(pass_data.get("serial", "")),
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
	draw_string(font, Vector2(w * 0.1, h * 0.65), date, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
	draw_string(font, Vector2(w * 0.1, h * 0.75), route, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
	_stamp(Vector2(cx, h * 0.87), h * 0.09, 1.0)


func _stamp(c: Vector2, rad: float, weight: float) -> void:
	if pass_data.get("stamp_shape") == "round":
		draw_arc(c, rad, 0, TAU, 64, STAMP, 3.0 * weight, true)
		draw_arc(c, rad * 0.72, 0, TAU, 64, STAMP, 1.5 * weight, true)
	else:
		var edge := Vector2(rad, rad * 0.75)
		draw_rect(Rect2(c - edge, edge * 2), STAMP, false, 3.0 * weight)
		draw_rect(Rect2(c - edge * 0.72, edge * 1.44), STAMP, false, 1.5 * weight)
	draw_line(c - Vector2(rad * 0.4, 0), c + Vector2(rad * 0.4, 0), STAMP, 2.0 * weight)
