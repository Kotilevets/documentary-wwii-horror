class_name UiText
extends RefCounted
## Subtitle and document text size (docs/ARCHITECTURE.md, «Удобство»).
## 1 — the sizes the screens were built with. The menu chrome stays as it is.

const SCALES: Array[float] = [1.0, 1.25, 1.5]


static func scale() -> float:
	return GameState.text_scale()


static func size(base: int) -> int:
	return maxi(1, int(round(float(base) * scale())))


static func apply(control: Control, base: int) -> void:
	control.add_theme_font_size_override("font_size", size(base))
