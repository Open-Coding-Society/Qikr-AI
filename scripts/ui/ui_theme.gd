extends RefCounted
## The one file for how every panel looks: colors, sizes and the helpers that
## build styled controls. Nothing else in the app sets a color or a text size.
##
## The look: dark glass panels with soft rounded corners, white text, one blue
## accent, pill buttons and full-image cards with the title over a dark fade.
## It is meant to sit well next to the headset's own system menus.

# Surfaces, darkest first.
const GLASS := Color(0.071, 0.078, 0.094, 0.94)
const SURFACE := Color(0.118, 0.129, 0.153, 1.0)
const SURFACE_HOVER := Color(0.165, 0.180, 0.212, 1.0)
const SURFACE_PRESSED := Color(0.094, 0.102, 0.122, 1.0)
const HAIRLINE := Color(1, 1, 1, 0.09)
const HAIRLINE_STRONG := Color(1, 1, 1, 0.22)
## A dark tint for a chip that sits on a picture, and "no color at all".
const SHADE := Color(0, 0, 0, 0.45)
const CLEAR := Color(0, 0, 0, 0)
## A picture that can't be chosen yet is dimmed.
const DIMMED := Color(0.62, 0.62, 0.62)
const UNDIMMED := Color(1, 1, 1)

# Text.
const TEXT := Color(0.965, 0.972, 0.984)
const TEXT_SOFT := Color(0.965, 0.972, 0.984, 0.72)
const TEXT_MUTED := Color(0.965, 0.972, 0.984, 0.48)

# The accent, and the colors that carry meaning.
const ACCENT := Color("#0A84FF")
const ACCENT_HOVER := Color("#3D9BFF")
const ACCENT_PRESSED := Color("#0668CC")
const ACCENT_SOFT := Color(0.039, 0.518, 1.0, 0.18)
const ON_ACCENT := Color(1, 1, 1)
const GOOD := Color("#34D399")
const GOOD_SOFT := Color(0.204, 0.827, 0.6, 0.16)
const WARN := Color("#FBBF24")
const WARN_SOFT := Color(0.984, 0.749, 0.141, 0.16)

# Corner radii (pixels in a panel's texture).
const RADIUS_PANEL := 44
const RADIUS_CARD := 30
const RADIUS_SMALL := 18
const RADIUS_PILL := 999

# Text sizes, in pixels of a panel's texture. Panels are drawn at about
# 1000 pixels per meter and read from 1.2 to 1.6 m, so the smallest text is
# about 26 mm tall: readable in a headset.
const SIZE_DISPLAY := 80
const SIZE_TITLE := 56
const SIZE_HEADING := 42
const SIZE_BODY := 34
const SIZE_SMALL := 29
const SIZE_TINY := 26
# Sizes that sit between those, named for what they are used for.
const SIZE_CARD_TITLE := 38
const SIZE_SPEECH := 38
const SIZE_STEP := 26
const SIZE_STAT := 76

## Two-color washes for a lesson with no picture yet, picked by its subject.
const WASHES := [
	[Color("#1D4ED8"), Color("#0F172A")],
	[Color("#BE123C"), Color("#1F1022")],
	[Color("#047857"), Color("#0B1F1A")],
	[Color("#7C3AED"), Color("#150F2E")],
	[Color("#C2410C"), Color("#1F130B")],
]

static var _bold: Font
static var _semibold: Font


## The heading font: the default font, made heavier.
static func bold() -> Font:
	if _bold == null:
		_bold = _weighted(0.7)
	return _bold


static func semibold() -> Font:
	if _semibold == null:
		_semibold = _weighted(0.35)
	return _semibold


static func _weighted(amount: float) -> Font:
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = amount
	return font


## A rounded box. `border` with zero alpha means no border.
static func box(fill: Color, radius := RADIUS_CARD, border := Color(0, 0, 0, 0), border_width := 2, margin := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.corner_detail = 12
	style.anti_aliasing = true
	style.set_content_margin_all(margin)
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(border_width)
	return style


## The dark glass every screen sits on.
static func glass_panel(margin := 48) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box(GLASS, RADIUS_PANEL, HAIRLINE, 2, margin))
	return panel


## A raised block inside a screen (a stat tile, a list, a speech bubble).
static func surface(margin := 28, radius := RADIUS_CARD, fill := SURFACE) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box(fill, radius, HAIRLINE, 2, margin))
	return panel


static func label(text: String, size := SIZE_BODY, color := TEXT, font: Font = null) -> Label:
	var out := Label.new()
	out.text = text
	out.add_theme_font_size_override("font_size", size)
	out.add_theme_color_override("font_color", color)
	if font:
		out.add_theme_font_override("font", font)
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


## A heading: heavy, and on one line unless `wrap` is set.
static func heading(text: String, size := SIZE_TITLE, wrap := false) -> Label:
	var out := label(text, size, TEXT, bold())
	if not wrap:
		out.autowrap_mode = TextServer.AUTOWRAP_OFF
		out.clip_text = true
		out.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return out


## The filled blue pill for the main action on a screen.
static func primary_button(text: String) -> Button:
	return _button(text, ACCENT, ACCENT_HOVER, ACCENT_PRESSED, Color.WHITE, Color(0, 0, 0, 0))


## A quiet pill for every other action.
static func secondary_button(text: String) -> Button:
	return _button(text, Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.05), TEXT, HAIRLINE)


static func _button(text: String, fill: Color, hover: Color, pressed: Color, font_color: Color, border: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", semibold())
	button.add_theme_font_size_override("font_size", SIZE_BODY)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, font_color)
	button.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	button.add_theme_stylebox_override("normal", _pill(fill, border))
	button.add_theme_stylebox_override("hover", _pill(hover, HAIRLINE_STRONG if border.a > 0.0 else border))
	button.add_theme_stylebox_override("pressed", _pill(pressed, border))
	button.add_theme_stylebox_override("disabled", _pill(Color(1, 1, 1, 0.05), HAIRLINE))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.custom_minimum_size = Vector2(0, 84)
	return button


static func _pill(fill: Color, border: Color) -> StyleBoxFlat:
	var style := box(fill, RADIUS_PILL, border, 2, 0)
	style.content_margin_left = 44
	style.content_margin_right = 44
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	return style


## A small rounded tag ("Computers", "6 steps", "Coming soon"). It stays the
## size of its text.
static func chip(text: String, fill := Color(1, 1, 1, 0.1), font_color := TEXT) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := box(fill, RADIUS_PILL)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text_label := label(text, SIZE_SMALL, font_color, semibold())
	text_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	panel.add_child(text_label)
	return panel


## A picture that fills a rounded frame, edge to edge. With no file at `path`
## it shows a soft two-color wash picked from `seed_text`, so a lesson without
## art still gets a card that looks finished.
static func image_frame(path: String, seed_text := "", radius := RADIUS_CARD) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	frame.add_theme_stylebox_override("panel", box(Color.WHITE, radius))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture = picture_for(path, seed_text)
	frame.add_child(picture)
	return frame


## The texture for a card: the file at `path`, or a wash.
static func picture_for(path: String, seed_text := "") -> Texture2D:
	if path != "" and ResourceLoader.exists(path):
		return load(path)
	return wash(seed_text)


## A diagonal two-color gradient; the same text always gets the same colors.
static func wash(seed_text: String) -> Texture2D:
	var pair: Array = WASHES[absi(hash(seed_text)) % WASHES.size()]
	var gradient := Gradient.new()
	gradient.set_color(0, pair[0])
	gradient.set_color(1, pair[1])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(1.0, 1.0)
	return texture


## The dark fade laid over the bottom of a picture so white text reads on it.
static func scrim(strength := 0.88) -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gradient.colors = PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.25 * strength), Color(0, 0, 0, strength)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 8
	texture.height = 256
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	var rect := TextureRect.new()
	rect.name = "Scrim"
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## A thin progress bar. Set `value` from 0 to 1.
static func progress_bar(value := 0.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12)
	bar.add_theme_stylebox_override("background", box(Color(1, 1, 1, 0.12), RADIUS_PILL))
	bar.add_theme_stylebox_override("fill", box(ACCENT, RADIUS_PILL))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar


static func spacer(width := 0, height := 0) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(width, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


## Minutes and seconds for a count of seconds: 75 -> "1:15".
static func clock_text(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]
