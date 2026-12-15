extends RefCounted
## Tema común de toda la interfaz: papel kraft, fichas crema con borde de madera, texto color tinta
## y botones de madera con relieve.

const PAPER := Color(0.87, 0.78, 0.63) # fondo de las pantallas completas
const CARD := Color(0.96, 0.92, 0.83) # fichas
const BG := Color(0.96, 0.92, 0.83, 0.9) # tarjetas del HUD sobre el juego
const INK := Color(0.27, 0.17, 0.08)
const TEXT := INK
const MUTED := Color(0.5, 0.4, 0.3)
const ACCENT := Color(0.62, 0.33, 0.1)
const WOOD := Color(0.47, 0.31, 0.17)
const BORDER := Color(0.55, 0.4, 0.25, 0.7)
const LIGHT := Color(0.98, 0.94, 0.85) # texto sobre madera
const GOOD := Color(0.3, 0.58, 0.22)
const WARN := Color(0.86, 0.45, 0.12)
const INFO := Color(0.25, 0.48, 0.72)


static func box(color: Color, radius := 10, margin := 12, border := BORDER, border_w := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.set_border_width_all(border_w)
	s.border_color = border
	return s


## Botón de madera con algo de relieve.
static func wood(color := WOOD, radius := 9) -> StyleBoxFlat:
	var s := box(color, radius, 8, color.darkened(0.35), 0)
	s.border_width_bottom = 3
	s.content_margin_left = 14
	s.content_margin_right = 14
	return s


static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", box(CARD, 12, 14, WOOD, 2))
	t.set_stylebox("panel", "Panel", box(CARD, 12, 14, WOOD, 2))
	t.set_stylebox("normal", "Button", wood())
	t.set_stylebox("hover", "Button", wood(WOOD.lightened(0.15)))
	t.set_stylebox("pressed", "Button", wood(WOOD.darkened(0.2)))
	t.set_stylebox("focus", "Button", wood())
	t.set_stylebox("disabled", "Button", wood(Color(0.68, 0.6, 0.5)))
	t.set_color("font_color", "Button", LIGHT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", LIGHT)
	t.set_color("font_focus_color", "Button", LIGHT)
	t.set_color("font_disabled_color", "Button", Color(0.9, 0.86, 0.78))
	t.set_stylebox("background", "ProgressBar", box(Color(0.78, 0.68, 0.53), 6, 0, BORDER, 0))
	t.set_stylebox("fill", "ProgressBar", box(GOOD, 6, 0, BORDER, 0))
	t.set_color("font_color", "ProgressBar", INK)
	t.set_stylebox("separator", "HSeparator", box(BORDER, 0, 0, BORDER, 0))
	t.set_stylebox("panel", "TooltipPanel", box(CARD, 6, 8))
	t.set_color("font_color", "TooltipLabel", INK)
	return t


## Fondo de papel kraft con grano, a pantalla completa.
static func paper(parent: Control) -> void:
	var bg := ColorRect.new()
	bg.color = PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(bg)
	var grain := TextureRect.new()
	grain.texture = grain_texture()
	grain.stretch_mode = TextureRect.STRETCH_TILE
	grain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(grain)


static var _grain: ImageTexture


## Grano de papel: puntitos claros y oscuros muy suaves que se repiten.
static func grain_texture() -> ImageTexture:
	if _grain == null:
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		for y in 128:
			for x in 128:
				var v := rng.randf()
				img.set_pixel(x, y, Color(0.3, 0.2, 0.1, 0.06) if v < 0.25 else (Color(1, 1, 1, 0.07) if v > 0.8 else Color(0, 0, 0, 0)))
		_grain = ImageTexture.create_from_image(img)
	return _grain
