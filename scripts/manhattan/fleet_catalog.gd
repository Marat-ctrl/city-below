extends VBoxContainer

const Glass := preload("res://scripts/ui/city_glass_theme.gd")
const IMAGES := "res://assets/ui/fleet/"
const FLEET := [
	{
		"id": "R62A", "image": "r62a.jpg", "status": "В сети",
		"description": "Стальные вагоны номерных линий",
		"game": "Линия 1; на других маршрутах эта модель служит временной заменой.",
		"real": "Подтверждённые примеры: 1, 6 и 42 St Shuttle (S).",
		"source": "https://data.ntsb.gov/Docket/Document/docBLOB?FileExtension=pdf&FileName=Manhattan%2C+NY+Factual+Final+revision-Rel.pdf&ID=17753558#page=5",
		"source_label": "Источник: NTSB",
	},
	{
		"id": "R211A", "image": "r211a.jpg", "inset": "r211a-interior.jpg", "status": "На стенде",
		"description": "Вагоны с закрытыми торцами",
		"game": "Отдельный стенд в Godot. В городском расписании модели пока нет.",
		"real": "Подтверждённые примеры: A, B, D и шаттл Rockaway Park (S).",
		"source": "https://www.mta.info/document/163121#page=32",
		"source_label": "Источник: MTA",
	},
	{
		"id": "R211T", "image": "r211t.jpg", "inset": "r211t-interior.jpg", "status": "На стенде",
		"description": "Сквозные проходы между вагонами",
		"game": "На стенде можно пройти всю секцию. В городском расписании модели пока нет.",
		"real": "G. Первый запуск открытых переходов на C был в феврале 2024 года.",
		"source": "https://www.mta.info/document/167241#page=9",
		"source_label": "Источник: MTA",
	},
	{
		"id": "R142", "image": "r142-stand.jpg", "inset": "r142-saloon.jpg", "status": "На стенде",
		"description": "Вагоны Bombardier для номерных линий",
		"game": "Отдельный стенд в Godot. В городском расписании модели пока нет.",
		"real": "Подтверждённые примеры: 2, 4 и 5.",
		"source": "https://future.mta.info/documents/MTA%202050%20-%20Modernizing%20Signals-Making%20Service%20More%20Reliable.pdf#page=15",
		"source_label": "Источник: MTA",
	},
	{
		"id": "R160B", "image": "r160b.jpg", "inset": "r160b-saloon.jpg", "status": "На стенде",
		"description": "Вагоны Kawasaki с приводом Siemens",
		"game": "Отдельный стенд в Godot. В городском расписании модели пока нет.",
		"real": "MTA показывает R160 на F. Версия Siemens заснята там в 2021 году.",
		"source": "https://www.flickr.com/photos/mtaphotos/55368738471/",
		"source_label": "Источник: MTA",
	},
	{
		"id": "R179", "image": "r179.jpg", "inset": "r179-interior.jpg", "status": "Не назначен",
		"description": "Стальные вагоны Bombardier с закрытыми торцами",
		"game": "Нет назначений в текущей сцене.",
		"real": "На J и Z используются восьмивагонные составы.",
		"source": "https://www.mta.info/document/152001#page=9",
		"source_label": "Источник: MTA",
	},
	{
		"id": "R188", "image": "r188.jpg", "inset": "r188-interior.jpg", "status": "Не назначен",
		"description": "Одиннадцативагонный Kawasaki для Flushing Line",
		"game": "Нет назначений в текущей сцене.",
		"real": "Локальный и экспресс-маршруты 7.",
		"source": "https://global.kawasaki.com/en/corp/newsroom/news/detail/new_york_city_transit_to_order_new_model_subway_cars.html",
		"source_label": "Источник: Kawasaki",
	},
]

var _cards: GridContainer
var _pictures: Array[TextureRect] = []
var _interior_insets: Array[PanelContainer] = []
var assigned_routes: Dictionary = {}


func build() -> void:
	if _cards != null:
		return
	add_theme_constant_override("separation", 13)
	var heading := _label("Подвижной состав", 24, Glass.TEXT)
	heading.add_theme_font_override("font", Glass.title())
	add_child(heading)
	add_child(_label("Модели City Below и подтверждённые примеры реальных назначений.", 14, Glass.MUTED))

	var scroll := ScrollContainer.new()
	scroll.name = "FleetScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_cards = GridContainer.new()
	_cards.name = "FleetCards"
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_cards)
	for entry: Dictionary in FLEET:
		var row := entry.duplicate()
		if assigned_routes.has(row.id):
			row.status = "В сети"
			row.game = "Ходит по городскому расписанию: %s." % ", ".join(assigned_routes[row.id])
			if row.id in ["R142", "R160B", "R211A", "R211T"]:
				row.game += " Стенд F6 тоже доступен."
		_cards.add_child(_card(row))


func place(view_size: Vector2, factor: float) -> void:
	if _cards == null:
		return
	_cards.columns = 5 if view_size.x >= 1200.0 else (2 if view_size.x >= 830.0 else 1)
	for axis: String in ["h", "v"]:
		_cards.add_theme_constant_override(axis + "_separation", roundi(12.0 * factor))
	for picture: TextureRect in _pictures:
		picture.custom_minimum_size.y = roundf(158.0 * factor)
	for inset: PanelContainer in _interior_insets:
		inset.offset_left = 6.0 * factor
		inset.offset_right = 92.0 * factor
		inset.offset_top = -64.0 * factor
		inset.offset_bottom = -6.0 * factor


func _card(row: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.name = row.id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var panel := Glass.pane(Glass.NESTED, Glass.LINE, 10)
	for side: String in ["left", "top", "right", "bottom"]:
		panel.set("content_margin_" + side, 12.0)
	card.add_theme_stylebox_override("panel", panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	card.add_child(body)

	var picture := TextureRect.new()
	picture.name = "ModelImage"
	picture.texture = load(IMAGES + String(row.image)) as Texture2D
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.tooltip_text = String(row.id)
	body.add_child(picture)
	_pictures.append(picture)
	if row.has("inset"):
		_add_interior_view(picture, row.inset)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	body.add_child(title_row)
	var title := _label(row.id, 23, Glass.TEXT)
	title.add_theme_font_override("font", Glass.title())
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_row.add_child(title)
	var status := _label(row.status, 12, Glass.ACCENT)
	status.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_row.add_child(status)
	body.add_child(_label(row.description, 14, Glass.MUTED))
	body.add_child(HSeparator.new())

	var game := _label("В игре: " + String(row.game), 14, Glass.TEXT)
	game.name = "GameUse"
	body.add_child(game)
	var real := _label("В Нью-Йорке: " + String(row.real), 14, Glass.MUTED)
	real.name = "RealUse"
	real.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(real)

	var citation := LinkButton.new()
	citation.text = row.source_label
	citation.uri = row.source
	citation.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	citation.set_meta("font_dp", 12)
	citation.add_theme_font_size_override("font_size", 12)
	citation.add_theme_color_override("font_color", Glass.ACCENT)
	body.add_child(citation)
	return card


func _add_interior_view(picture: TextureRect, image: String) -> void:
	var inset := PanelContainer.new()
	inset.name = "InsetView"
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interior_insets.append(inset)
	var frame := Glass.pane(Glass.MAP_PANEL, Glass.EDGE, 4)
	for side: String in ["left", "top", "right", "bottom"]:
		frame.set("content_margin_" + side, 2.0)
	inset.add_theme_stylebox_override("panel", frame)
	picture.add_child(inset)
	inset.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	var photo := TextureRect.new()
	photo.texture = load(IMAGES + image) as Texture2D
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.add_child(photo)


func _label(words: String, font_px: int, color: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.set_meta("font_dp", font_px)
	label.add_theme_font_size_override("font_size", font_px)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
