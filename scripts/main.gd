extends Node3D

const GEO_DATA_PATH := "res://data/world_countries.geojson"
const GLOBE_RADIUS := 2.4
const MAIN_COUNTRIES: Array[String] = ["Российская Федерация", "США", "Китай", "Индия", "Бразилия", "Германия", "Япония", "Франция"]
# The map names countries in English; these eight are stored under Russian names in states and saves.
const COUNTRY_BY_ADMIN := {
    "Russia": "Российская Федерация",
    "United States of America": "США",
    "China": "Китай",
    "India": "Индия",
    "Brazil": "Бразилия",
    "Germany": "Германия",
    "Japan": "Япония",
    "France": "Франция"
}
const MIN_POPULATION := 100000
const STORAGE_LIMIT := 5000
const LOG_LIMIT := 150

# Layout of the 1280-wide canvas: status and log on the left, globe or an open panel in the middle, actions on the right.
const EDGE := 14
const LEFT_COLUMN := 400
const RIGHT_COLUMN := 350

var save_path: String = "user://world_dominion_save.cfg"
var game_started: bool = false
var treasury: int = 1200
var science: int = 0
var stability: int = 82
var population: int = 1000000
var employment_rate: int = 72
var education_level: int = 50
var living_standard: int = 50
var migration_balance: int = 0
var month: int = 1
var year: int = 2026
var selected_country: String = "Российская Федерация"
var monthly_balance: int = 0
var technologies: Dictionary = {"Индустриализация": false, "Образование": false, "Городское планирование": false}
var buildings: Dictionary = {"Город": 0, "Завод": 0, "Электростанция": 0, "Научный центр": 0, "Нефтегазовый комплекс": 0, "Шахта": 0, "Ферма": 0}
var country_states: Dictionary = {}
var resources: Dictionary = {"Продовольствие": 500, "Энергия": 500, "Материалы": 500}
var natural_reserves: Dictionary = {"Топливо": 1000, "Руды": 1000, "Плодородные земли": 1000}

var treasury_label: Label
var status_label: Label
var population_label: Label
var economy_label: Label
var resource_label: Label
var profile_panel: PanelContainer
var profile_info_label: Label
var log_label: Label
var log_lines: PackedStringArray = []
var globe: MeshInstance3D
var globe_yaw: float = 0.0
var globe_pitch: float = 0.0
var globe_tween: Tween
var country_shapes: Dictionary = {}
var borders: MeshInstance3D
var country_highlight: MeshInstance3D
var country_picker: OptionButton
var camera: Camera3D
var dragging: bool = false
var press_position: Vector2 = Vector2.ZERO
var press_moved: bool = false
var city_sites: Array[Dictionary] = []
var city_markers: Array[Node3D] = []
var touch_points: Dictionary = {}
var pinch_distance: float = 0.0
var game_mode: String = "Песочница"
var interface_root: Control
var modal_shade: ColorRect
var main_menu_panel: PanelContainer
var menu_country_picker: OptionButton
var continue_button: Button
var new_game_dialog: ConfirmationDialog
var pending_game_mode: String = ""
var diplomacy_panel: PanelContainer
var diplomacy_target_picker: OptionButton
var diplomacy_status_label: Label
var resource_trade_picker: OptionButton
var resource_trade_quote_label: Label
var diplomacy_relations: Dictionary = {}
var diplomacy_agreements: Dictionary = {}
var government_policies: Dictionary = {}
var policy_panel: PanelContainer
var policy_status_label: Label
var tax_rate: int = 10
var budget_priority: String = "Сбалансированный"
var tax_picker: OptionButton
var priority_picker: OptionButton
var country_cities: Array[Dictionary] = []
var city_panel: PanelContainer
var city_picker: OptionButton
var city_info_label: Label
var city_specialization_picker: OptionButton
var city_name_input: LineEdit
var objective_label: Label
var victory_panel: PanelContainer
var campaign_won: bool = false
var tutorial_completed: bool = false
var tutorial_step: int = 0
var tutorial_from_menu: bool = false
var tutorial_panel: PanelContainer
var tutorial_text: Label
var tutorial_next_button: Button

func _ready() -> void:
    randomize()
    _make_world()
    _make_interface()
    _load_country_borders()
    if FileAccess.file_exists(save_path):
        _load_game()
    if not game_started:
        _activate_country_state(selected_country)
        _show_current_country()
    _show_main_menu()
    _log("WORLD DOMINION готова. Выберите режим игры.")

func _make_world() -> void:
    var sphere := SphereMesh.new()
    sphere.radius = GLOBE_RADIUS
    sphere.height = GLOBE_RADIUS * 2.0
    sphere.radial_segments = 96
    sphere.rings = 48
    globe = MeshInstance3D.new()
    globe.name = "Earth"
    globe.mesh = sphere
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.055, 0.24, 0.34)
    material.metallic = 0.18
    material.roughness = 0.72
    material.emission_enabled = true
    material.emission = Color(0.015, 0.07, 0.10)
    globe.material_override = material
    add_child(globe)

    camera = Camera3D.new()
    camera.position = Vector3(0, 0, 5.8)
    camera.current = true
    add_child(camera)

    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-28, -35, 0)
    light.light_energy = 1.35
    add_child(light)

    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_CLEAR_COLOR
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.16, 0.23, 0.34)
    environment.ambient_light_energy = 0.65
    env.environment = environment
    add_child(env)


func _load_country_borders() -> void:
    var file := FileAccess.open(GEO_DATA_PATH, FileAccess.READ)
    if file == null:
        _log("Геоданные пока недоступны.")
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    if not parsed is Dictionary or not parsed.has("features"):
        _log("Не удалось прочитать географические данные.")
        return
    for feature in parsed["features"]:
        _read_country_shape(feature)
    if country_shapes.is_empty():
        _log("Границы стран не найдены в геоданных.")
        return
    borders = MeshInstance3D.new()
    borders.name = "CountryBorders"
    borders.mesh = _outline_mesh(country_shapes.values(), 1.0)
    borders.material_override = _line_material(Color(0.35, 0.82, 0.92, 0.9))
    globe.add_child(borders)

# Keeps only what the game needs, so the 3 MB file is parsed once per launch instead of on every tap.
func _read_country_shape(feature: Dictionary) -> void:
    var properties: Dictionary = feature.get("properties", {})
    var geometry: Variant = feature.get("geometry")
    if not geometry is Dictionary:
        return
    var source_polygons: Array = geometry.get("coordinates", [])
    if str(geometry.get("type", "")) == "Polygon":
        source_polygons = [source_polygons]
    var polygons: Array[Dictionary] = []
    for source_polygon in source_polygons:
        var rings: Array[PackedVector2Array] = []
        for source_ring in source_polygon:
            var ring := PackedVector2Array()
            for point in source_ring:
                ring.append(Vector2(float(point[0]), float(point[1])))
            rings.append(ring)
        if rings.is_empty() or rings[0].size() < 3:
            continue
        var bounds := Rect2(rings[0][0], Vector2.ZERO)
        for point in rings[0]:
            bounds = bounds.expand(point)
        polygons.append({"rings": rings, "bounds": bounds})
    if polygons.is_empty():
        return
    var admin_name := str(properties.get("ADMIN", ""))
    var country := str(COUNTRY_BY_ADMIN.get(admin_name, admin_name))
    var title := country
    if not country in MAIN_COUNTRIES:
        title = str(properties.get("NAME_RU", country))
        title = title.left(1).to_upper() + title.substr(1)
    var label_point := Vector2(float(properties.get("LABEL_X", 999.0)), float(properties.get("LABEL_Y", 999.0)))
    country_shapes[country] = {
        "title": title,
        "population": int(properties.get("POP_EST", 0)),
        "polygons": polygons,
        "center": _inner_point(polygons, label_point)
    }

# Longitude and latitude of a point that is certainly inside the country.
func _inner_point(polygons: Array[Dictionary], label_point: Vector2) -> Vector2:
    if _point_in_polygons(label_point, polygons):
        return label_point
    var largest: Dictionary = polygons[0]
    for polygon in polygons:
        if polygon["bounds"].get_area() > largest["bounds"].get_area():
            largest = polygon
    var bounds: Rect2 = largest["bounds"]
    var inner := bounds.get_center()
    var inner_distance := INF
    for row in range(1, 40):
        for column in range(1, 40):
            var candidate := bounds.position + bounds.size * Vector2(column, row) / 40.0
            var distance := candidate.distance_squared_to(bounds.get_center())
            if distance < inner_distance and _point_in_polygons(candidate, [largest]):
                inner = candidate
                inner_distance = distance
    return inner

func _outline_mesh(shapes: Array, lift: float) -> ArrayMesh:
    var points := PackedVector3Array()
    for shape in shapes:
        for polygon in shape["polygons"]:
            for ring: PackedVector2Array in polygon["rings"]:
                var previous := ring[0]
                var previous_point := _geo_to_sphere(previous.x, previous.y) * lift
                for index in range(1, ring.size()):
                    var current := ring[index]
                    var current_point := _geo_to_sphere(current.x, current.y) * lift
                    # The map is cut along the 180th meridian; that cut is not a border.
                    var along_cut := absf(previous.x) > 179.99 and absf(current.x) > 179.99
                    if not along_cut and absf(previous.x - current.x) < 180.0:
                        points.append(previous_point)
                        points.append(current_point)
                    previous = current
                    previous_point = current_point
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = points
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
    return mesh

func _line_material(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = color
    return material

func _country_title(country: String) -> String:
    return str(country_shapes.get(country, {}).get("title", country))

func _geo_to_sphere(longitude: float, latitude: float) -> Vector3:
    var lon: float = deg_to_rad(longitude)
    var lat: float = deg_to_rad(latitude)
    var radius: float = 2.412
    return Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon)) * radius

func _make_interface() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    interface_root = Control.new()
    interface_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    # Empty space belongs to the globe: let touches through to _unhandled_input.
    interface_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    interface_root.theme = _make_theme()
    layer.add_child(interface_root)

    _make_status_column()
    _make_globe_controls()
    _make_country_controls()
    _make_diplomacy_panel()
    _make_policy_panel()
    _make_city_panel()
    _make_profile_panel()

    modal_shade = ColorRect.new()
    modal_shade.color = Color(0.0, 0.01, 0.03, 0.75)
    modal_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    modal_shade.theme = interface_root.theme
    layer.add_child(modal_shade)
    var modal_center := CenterContainer.new()
    modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    modal_shade.add_child(modal_center)
    _create_victory_panel(modal_center)
    _create_main_menu(modal_center)
    _create_tutorial_panel(modal_center)
    for window in [victory_panel, main_menu_panel, tutorial_panel]:
        window.visibility_changed.connect(_update_modal_shade)
    _update_modal_shade()

    get_window().size_changed.connect(_fit_screen)
    _fit_screen()

# While a modal window is open the game behind it must not react to touches.
func _update_modal_shade() -> void:
    modal_shade.visible = victory_panel.visible or main_menu_panel.visible or tutorial_panel.visible

func _fit_screen() -> void:
    var window := get_window()
    var window_size := Vector2(window.size)
    if window_size.x <= 0.0 or window_size.y <= 0.0:
        return
    # Phones are wider than the 16:9 base canvas: spend the extra width on larger text and buttons.
    var factor := clampf(window_size.aspect() / (16.0 / 9.0), 1.0, 1.25)
    if not is_equal_approx(window.content_scale_factor, factor):
        window.content_scale_factor = factor
    if not OS.has_feature("mobile"):
        return
    # Keep the interface clear of a camera cutout. If there is none, do not ask for the safe area: it is given in
    # screen coordinates, and on a tablet held upright the game gets a window in the middle of the screen.
    var safe_area := Rect2(Vector2.ZERO, window_size)
    if not DisplayServer.get_display_cutouts().is_empty():
        safe_area = Rect2(DisplayServer.get_display_safe_area())
    var canvas_scale := get_viewport().get_visible_rect().size.x / window_size.x
    interface_root.offset_left = maxf(0.0, safe_area.position.x) * canvas_scale
    interface_root.offset_right = -maxf(0.0, window_size.x - safe_area.end.x) * canvas_scale
    interface_root.offset_top = maxf(0.0, safe_area.position.y) * canvas_scale
    interface_root.offset_bottom = -maxf(0.0, window_size.y - safe_area.end.y) * canvas_scale

func _make_theme() -> Theme:
    var theme := Theme.new()
    theme.default_font_size = 17
    theme.set_stylebox("panel", "PanelContainer", _flat_style(Color(0.03, 0.06, 0.10), Color(0.16, 0.34, 0.46), 12))
    theme.set_stylebox("panel", "AcceptDialog", _flat_style(Color(0.05, 0.10, 0.16), Color(0.95, 0.65, 0.15), 18))
    theme.set_stylebox("normal", "Button", _flat_style(Color(0.09, 0.17, 0.25), Color(0.18, 0.36, 0.48), 10))
    theme.set_stylebox("hover", "Button", _flat_style(Color(0.11, 0.21, 0.30), Color(0.24, 0.46, 0.60), 10))
    theme.set_stylebox("pressed", "Button", _flat_style(Color(0.05, 0.10, 0.16), Color(0.35, 0.82, 0.92), 10))
    theme.set_stylebox("disabled", "Button", _flat_style(Color(0.05, 0.08, 0.12), Color(0.10, 0.18, 0.24), 10))
    theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
    theme.set_stylebox("normal", "LineEdit", _flat_style(Color(0.02, 0.04, 0.07), Color(0.18, 0.36, 0.48), 10))
    theme.set_stylebox("focus", "LineEdit", _flat_style(Color.TRANSPARENT, Color(0.35, 0.82, 0.92), 10))
    theme.set_stylebox("panel", "PopupMenu", _flat_style(Color(0.05, 0.10, 0.16), Color(0.24, 0.46, 0.60), 8))
    theme.set_constant("v_separation", "PopupMenu", 18)
    theme.set_constant("arrow_margin", "OptionButton", 12)
    return theme

func _flat_style(background: Color, border: Color, margin: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = background
    style.border_color = border
    style.set_border_width_all(1)
    style.set_corner_radius_all(7)
    style.set_content_margin_all(margin)
    return style

func _add_label(parent: Control, text: String = "", font_size: int = 17) -> Label:
    var label := Label.new()
    label.text = text
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.add_theme_font_size_override("font_size", font_size)
    parent.add_child(label)
    return label

# For buttons inside panels: MOUSE_FILTER_PASS lets a swipe that starts on the button scroll the list.
func _add_button(parent: Control, text: String, action: Callable) -> Button:
    var button := Button.new()
    button.text = text
    button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART # Otherwise a long caption would widen the whole panel.
    button.mouse_filter = Control.MOUSE_FILTER_PASS
    button.pressed.connect(action)
    parent.add_child(button)
    return button

func _add_picker(parent: Control, items: Array) -> OptionButton:
    var picker := OptionButton.new()
    for item in items:
        picker.add_item(str(item))
    picker.fit_to_longest_item = false
    picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    picker.mouse_filter = Control.MOUSE_FILTER_PASS
    picker.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
    parent.add_child(picker)
    return picker

func _add_scroll_box(parent: Control) -> VBoxContainer:
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    # Without a dead zone the slightest finger jitter turns a tap into a scroll.
    scroll.scroll_deadzone = 12
    parent.add_child(scroll)
    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    margin.add_theme_constant_override("margin_right", 6)
    scroll.add_child(margin)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 8)
    margin.add_child(box)
    return box

func _scroll_of(box: VBoxContainer) -> ScrollContainer:
    return box.get_parent().get_parent() as ScrollContainer

# A panel in the middle column: the title and the close button stay in place, the content scrolls.
func _make_center_panel(title: String, close_action: Callable) -> VBoxContainer:
    var panel := PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_FULL_RECT)
    panel.offset_left = EDGE * 2 + LEFT_COLUMN
    panel.offset_right = -EDGE * 2 - RIGHT_COLUMN
    panel.offset_top = EDGE
    panel.offset_bottom = -EDGE
    panel.visible = false
    interface_root.add_child(panel)
    var frame := VBoxContainer.new()
    frame.add_theme_constant_override("separation", 10)
    panel.add_child(frame)
    _add_label(frame, title, 21)
    var box := _add_scroll_box(frame)
    _add_button(frame, "ЗАКРЫТЬ", close_action)
    return box

func _panel_of(box: VBoxContainer) -> PanelContainer:
    return _scroll_of(box).get_parent().get_parent() as PanelContainer

func _make_status_column() -> void:
    var column := VBoxContainer.new()
    column.set_anchors_preset(Control.PRESET_LEFT_WIDE)
    column.offset_left = EDGE
    column.offset_right = EDGE + LEFT_COLUMN
    column.offset_top = EDGE
    column.offset_bottom = -EDGE
    column.add_theme_constant_override("separation", EDGE)
    column.mouse_filter = Control.MOUSE_FILTER_IGNORE
    interface_root.add_child(column)

    var header := PanelContainer.new()
    column.add_child(header)
    var header_box := VBoxContainer.new()
    header.add_child(header_box)
    _add_label(header_box, "WORLD DOMINION", 24)
    treasury_label = _add_label(header_box)
    status_label = _add_label(header_box, "", 16)
    population_label = _add_label(header_box, "", 16)
    economy_label = _add_label(header_box, "", 16)
    resource_label = _add_label(header_box, "", 16)
    objective_label = _add_label(header_box, "", 14)

    var log_panel := PanelContainer.new()
    log_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(log_panel)
    var log_box := _add_scroll_box(log_panel)
    log_label = _add_label(log_box, "", 14)
    var log_scroll := _scroll_of(log_box)
    var log_bar := log_scroll.get_v_scroll_bar()
    log_bar.changed.connect(func(): log_scroll.scroll_vertical = int(log_bar.max_value))

func _make_globe_controls() -> void:
    var hint := _add_label(interface_root, "Проведите пальцем — вращение | Коснитесь страны — выбор", 14)
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.modulate = Color(1.0, 1.0, 1.0, 0.7)
    hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
    hint.offset_left = EDGE * 2 + LEFT_COLUMN
    hint.offset_right = -EDGE * 2 - RIGHT_COLUMN
    hint.offset_top = EDGE

    var zoom_box := HBoxContainer.new()
    zoom_box.alignment = BoxContainer.ALIGNMENT_CENTER
    zoom_box.add_theme_constant_override("separation", 12)
    zoom_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    zoom_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    zoom_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
    zoom_box.offset_left = EDGE * 2 + LEFT_COLUMN
    zoom_box.offset_right = -EDGE * 2 - RIGHT_COLUMN
    zoom_box.offset_top = -EDGE - 50
    zoom_box.offset_bottom = -EDGE
    interface_root.add_child(zoom_box)
    var zoom_out := Button.new()
    zoom_out.text = "−"
    zoom_out.custom_minimum_size = Vector2(64, 50)
    zoom_out.pressed.connect(_zoom_out)
    zoom_box.add_child(zoom_out)
    var zoom_in := Button.new()
    zoom_in.text = "+"
    zoom_in.custom_minimum_size = Vector2(64, 50)
    zoom_in.pressed.connect(_zoom_in)
    zoom_box.add_child(zoom_in)

func _make_country_controls() -> void:
    var controls := PanelContainer.new()
    controls.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
    controls.grow_horizontal = Control.GROW_DIRECTION_BEGIN
    controls.offset_left = -EDGE - RIGHT_COLUMN
    controls.offset_right = -EDGE
    controls.offset_top = EDGE
    controls.offset_bottom = -EDGE
    interface_root.add_child(controls)
    var frame := VBoxContainer.new()
    frame.add_theme_constant_override("separation", 10)
    controls.add_child(frame)
    _add_label(frame, "УПРАВЛЕНИЕ СТРАНОЙ", 18)
    country_picker = _add_picker(frame, MAIN_COUNTRIES)
    for index in range(MAIN_COUNTRIES.size()):
        country_picker.set_item_metadata(index, MAIN_COUNTRIES[index])
    country_picker.item_selected.connect(_on_country_selected)

    var box := _add_scroll_box(frame)
    _add_button(box, "УПРАВЛЕНИЕ ГОРОДАМИ", _toggle_city_panel)
    _add_button(box, "ПРОФИЛЬ ГОСУДАРСТВА", _toggle_country_profile)
    _add_button(box, "ДИПЛОМАТИЯ И СОГЛАШЕНИЯ", _toggle_diplomacy_panel)
    _add_button(box, "ГОСУДАРСТВЕННЫЕ ПРОГРАММЫ", _toggle_policy_panel)

    _add_label(box, "СТРОИТЕЛЬСТВО", 16)
    _add_build_button(box, "Город", 300)
    _add_build_button(box, "Завод", 250)
    _add_build_button(box, "Электростанция", 220)
    _add_build_button(box, "Научный центр", 350)
    _add_label(box, "ДОБЫЧА И СЕЛЬСКОЕ ХОЗЯЙСТВО", 16)
    _add_build_button(box, "Нефтегазовый комплекс", 420)
    _add_build_button(box, "Шахта", 320)
    _add_build_button(box, "Ферма", 180)

    _add_label(box, "ИССЛЕДОВАНИЯ, ОЧКИ НАУКИ", 16)
    _add_tech_button(box, "Индустриализация", 40)
    _add_tech_button(box, "Образование", 55)
    _add_tech_button(box, "Городское планирование", 65)

    _add_label(box, "ИГРА", 16)
    _add_button(box, "СОХРАНИТЬ ИГРУ", _save_game.bind(true))
    _add_button(box, "ЗАГРУЗИТЬ СОХРАНЕНИЕ", _load_game)
    _add_button(box, "ГЛАВНОЕ МЕНЮ", _show_main_menu)

    # The main action of a turn stays on screen no matter how far the list is scrolled.
    var next_button := _add_button(frame, "ЗАВЕРШИТЬ МЕСЯЦ  →", _next_month)
    next_button.custom_minimum_size = Vector2(0, 54)
    for state in ["normal", "hover", "pressed"]:
        var brightness := 0.8 if state == "pressed" else 1.0
        next_button.add_theme_stylebox_override(state, _flat_style(Color(0.95, 0.65, 0.15) * brightness, Color(1.0, 0.8, 0.4), 10))
    for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
        next_button.add_theme_color_override(color_name, Color(0.08, 0.05, 0.0))

func _add_build_button(parent: VBoxContainer, kind: String, cost: int) -> void:
    _add_button(parent, kind + " — " + str(cost), _build.bind(kind, cost))

func _add_tech_button(parent: VBoxContainer, technology: String, cost: int) -> void:
    _add_button(parent, technology + " — " + str(cost), _research_technology.bind(technology, cost))

func _make_diplomacy_panel() -> void:
    var box := _make_center_panel("МЕЖДУНАРОДНЫЕ ОТНОШЕНИЯ", _toggle_diplomacy_panel)
    diplomacy_panel = _panel_of(box)
    _add_label(box, "Развивайте связи, заключайте торговые и научные соглашения.")
    diplomacy_target_picker = _add_picker(box, MAIN_COUNTRIES)
    diplomacy_target_picker.item_selected.connect(_refresh_diplomacy_ui)
    diplomacy_status_label = _add_label(box)
    _add_button(box, "УСТАНОВИТЬ ДИАЛОГ — 60", _diplomatic_dialogue)
    _add_button(box, "ТОРГОВОЕ СОГЛАШЕНИЕ — 180", _sign_trade_agreement)
    _add_button(box, "НАУЧНЫЙ ОБМЕН — 150", _sign_science_agreement)
    _add_label(box, "ТОРГОВЛЯ РЕСУРСАМИ")
    _add_label(box, "При активном торговом соглашении можно покупать и продавать партии по 50 единиц.")
    resource_trade_picker = _add_picker(box, ["Продовольствие", "Энергия", "Материалы"])
    resource_trade_picker.item_selected.connect(_refresh_diplomacy_ui)
    resource_trade_quote_label = _add_label(box)
    _add_button(box, "КУПИТЬ 50", _trade_resource.bind(true))
    _add_button(box, "ПРОДАТЬ 50", _trade_resource.bind(false))

func _make_policy_panel() -> void:
    var box := _make_center_panel("ГОСУДАРСТВЕННЫЕ ПРОГРАММЫ", _toggle_policy_panel)
    policy_panel = _panel_of(box)
    _add_label(box, "Единовременное финансирование запускает постоянную программу с ежемесячными расходами и бонусами.")
    policy_status_label = _add_label(box)
    _add_button(box, "ОБРАЗОВАНИЕ — запуск 160", _activate_policy.bind("Образование"))
    _add_button(box, "ИНФРАСТРУКТУРА — запуск 180", _activate_policy.bind("Инфраструктура"))
    _add_button(box, "ОБЩЕСТВЕННЫЕ СЛУЖБЫ — запуск 140", _activate_policy.bind("Общественные службы"))
    _add_label(box, "НАЛОГОВАЯ СТАВКА")
    tax_picker = _add_picker(box, ["5%", "10%", "15%", "20%", "25%"])
    tax_picker.select(1)
    _add_label(box, "ПРИОРИТЕТ БЮДЖЕТА")
    priority_picker = _add_picker(box, ["Сбалансированный", "Экономика", "Наука", "Общественные службы"])
    _add_button(box, "ПРИМЕНИТЬ НАЛОГИ И БЮДЖЕТ", _apply_government_settings)

func _make_city_panel() -> void:
    var box := _make_center_panel("УПРАВЛЕНИЕ ГОРОДАМИ", _toggle_city_panel)
    city_panel = _panel_of(box)
    city_picker = _add_picker(box, [])
    city_picker.item_selected.connect(_on_city_selected)
    # The name field is at the top so that the on-screen keyboard does not cover it.
    city_name_input = LineEdit.new()
    city_name_input.placeholder_text = "Новое название города"
    city_name_input.max_length = 24
    city_name_input.text_submitted.connect(func(_text: String): _rename_city())
    box.add_child(city_name_input)
    _add_button(box, "ПЕРЕИМЕНОВАТЬ ГОРОД", _rename_city)
    city_info_label = _add_label(box)
    _add_button(box, "УЛУЧШИТЬ ГОРОД (цена указана в описании)", _upgrade_city)
    _add_label(box, "СПЕЦИАЛИЗАЦИЯ ГОРОДА")
    city_specialization_picker = _add_picker(box, ["Жилой", "Промышленный", "Научный", "Сельскохозяйственный"])
    _add_button(box, "ИЗМЕНИТЬ СПЕЦИАЛИЗАЦИЮ", _apply_city_specialization)

func _make_profile_panel() -> void:
    var box := _make_center_panel("ПРОФИЛЬ ГОСУДАРСТВА", _toggle_country_profile)
    profile_panel = _panel_of(box)
    profile_info_label = _add_label(box)

func _make_modal_panel(parent: Control, width: int) -> VBoxContainer:
    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(width, 0)
    panel.visible = false
    parent.add_child(panel)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 10)
    panel.add_child(box)
    return box

func _create_victory_panel(parent: Control) -> void:
    var box := _make_modal_panel(parent, 480)
    victory_panel = box.get_parent()
    var title := _add_label(box, "КАМПАНИЯ ЗАВЕРШЕНА", 24)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    var text := _add_label(box, "Вы достигли целей развития государства. Теперь можно продолжить игру в свободном режиме.")
    text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _add_button(box, "ПРОДОЛЖИТЬ ИГРУ", func(): victory_panel.visible = false)

func _create_tutorial_panel(parent: Control) -> void:
    var box := _make_modal_panel(parent, 560)
    tutorial_panel = box.get_parent()
    var title := _add_label(box, "ПЕРВЫЕ ШАГИ В WORLD DOMINION", 21)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tutorial_text = _add_label(box)
    tutorial_text.custom_minimum_size = Vector2(0, 190)
    tutorial_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    tutorial_next_button = _add_button(box, "ДАЛЕЕ", _advance_tutorial)
    tutorial_next_button.custom_minimum_size = Vector2(0, 50)
    _add_button(box, "ЗАКРЫТЬ ОБУЧЕНИЕ", _finish_tutorial)

func _create_main_menu(parent: Control) -> void:
    var box := _make_modal_panel(parent, 520)
    main_menu_panel = box.get_parent()
    var title := _add_label(box, "WORLD DOMINION", 32)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    var subtitle := _add_label(box, "СТРАТЕГИЯ. ЗЕМЛЯ. ТВОЁ РЕШЕНИЕ.", 15)
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    continue_button = _add_button(box, "ПРОДОЛЖИТЬ СОХРАНЕНИЕ", _continue_game)
    continue_button.custom_minimum_size = Vector2(0, 52)
    _add_label(box, "НОВАЯ ИГРА: СТРАНА И РЕЖИМ", 16)
    menu_country_picker = _add_picker(box, MAIN_COUNTRIES)
    var campaign_button := _add_button(box, "КАМПАНИЯ — современный мир", _request_new_game.bind("Кампания"))
    campaign_button.custom_minimum_size = Vector2(0, 52)
    var sandbox_button := _add_button(box, "ПЕСОЧНИЦА — свободная игра", _request_new_game.bind("Песочница"))
    sandbox_button.custom_minimum_size = Vector2(0, 52)
    _add_button(box, "ОБУЧЕНИЕ И ПРАВИЛА", _show_tutorial)
    var footer := _add_label(box, "Прогресс сохраняется автоматически", 14)
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

    new_game_dialog = ConfirmationDialog.new()
    new_game_dialog.borderless = true
    new_game_dialog.ok_button_text = "НАЧАТЬ ЗАНОВО"
    new_game_dialog.cancel_button_text = "ОТМЕНА"
    new_game_dialog.dialog_autowrap = true
    new_game_dialog.min_size = Vector2i(480, 0)
    new_game_dialog.confirmed.connect(func(): _start_new_game(pending_game_mode))
    main_menu_panel.add_child(new_game_dialog)

func _tutorial_pages() -> Array[String]:
    return [
        "1/6. ВЫБОР СТРАНЫ\nКоснитесь нужной страны на глобусе или выберите её в списке справа. Вращайте Землю одним пальцем, масштаб меняйте кнопками + и − или жестом двумя пальцами.",
        "2/6. ЭКОНОМИКА\nВ верхней панели находятся казна, наука, население, месячный баланс и запасы ресурсов. Следите за балансом: отрицательный результат постепенно снижает стабильность.",
        "3/6. СТРОИТЕЛЬСТВО И РЕСУРСЫ\nСоздавайте города, заводы, электростанции и научные центры. Нефтегазовые комплексы и шахты добывают конечные запасы топлива и руды, фермы производят продовольствие на основе земельного потенциала. Для строительства нужны деньги и материалы.",
        "4/6. ИССЛЕДОВАНИЯ\nНаучные очки открывают технологии. Индустриализация повышает доход, образование увеличивает науку, городское планирование ускоряет рост населения.",
        "5/6. ГОСУДАРСТВО И ДИПЛОМАТИЯ\nНастраивайте налоги и бюджет, запускайте государственные программы, улучшайте отношения с другими странами и заключайте торговые или научные соглашения.",
        "6/6. ХОД И ЦЕЛЬ\nКнопка «Завершить месяц» продвигает время и рассчитывает экономику, ресурсы, рост населения и события. В кампании выполните цели, показанные в верхней панели. В песочнице ограничений по победе нет."
    ]

func _show_tutorial() -> void:
    if not is_instance_valid(tutorial_panel):
        return
    tutorial_step = 0
    tutorial_from_menu = is_instance_valid(main_menu_panel) and main_menu_panel.visible
    tutorial_panel.visible = true
    if is_instance_valid(main_menu_panel):
        main_menu_panel.visible = false
    _refresh_tutorial_page()

func _refresh_tutorial_page() -> void:
    var pages := _tutorial_pages()
    tutorial_step = clampi(tutorial_step, 0, pages.size() - 1)
    tutorial_text.text = pages[tutorial_step]
    tutorial_next_button.text = "ЗАВЕРШИТЬ" if tutorial_step == pages.size() - 1 else "ДАЛЕЕ"

func _advance_tutorial() -> void:
    if tutorial_step >= _tutorial_pages().size() - 1:
        _finish_tutorial()
        return
    tutorial_step += 1
    _refresh_tutorial_page()

func _finish_tutorial() -> void:
    tutorial_completed = true
    tutorial_panel.visible = false
    _save_game()
    if tutorial_from_menu and is_instance_valid(main_menu_panel):
        main_menu_panel.visible = true
    tutorial_from_menu = false

func _center_panels() -> Array[PanelContainer]:
    return [profile_panel, diplomacy_panel, policy_panel, city_panel]

func _close_center_panels() -> bool:
    var was_open := false
    for panel in _center_panels():
        was_open = was_open or panel.visible
        panel.visible = false
    return was_open

func _toggle_center_panel(panel: PanelContainer) -> void:
    var open := not panel.visible
    _close_center_panels()
    panel.visible = open
    _refresh_ui()

func _toggle_country_profile() -> void:
    _toggle_center_panel(profile_panel)


func _toggle_diplomacy_panel() -> void:
    _toggle_center_panel(diplomacy_panel)


func _toggle_policy_panel() -> void:
    _sync_government_pickers()
    _toggle_center_panel(policy_panel)


func _sync_government_pickers() -> void:
    if is_instance_valid(tax_picker):
        var tax_index := 1
        for i in range(tax_picker.item_count):
            if tax_picker.get_item_text(i) == str(tax_rate) + "%":
                tax_index = i
                break
        tax_picker.select(tax_index)
    if is_instance_valid(priority_picker):
        for i in range(priority_picker.item_count):
            if priority_picker.get_item_text(i) == budget_priority:
                priority_picker.select(i)
                break


func _apply_government_settings() -> void:
    var selected_tax := int(tax_picker.get_item_text(tax_picker.selected).trim_suffix("%"))
    var selected_priority := priority_picker.get_item_text(priority_picker.selected)
    if selected_tax >= 20 and stability < 10:
        _log("Стабильность слишком низкая для резкого повышения налогов.")
        return
    tax_rate = selected_tax
    budget_priority = selected_priority
    _log("Государственная политика обновлена: налог " + str(tax_rate) + "%, приоритет — «" + budget_priority + "».")
    _refresh_policy_ui()
    _refresh_ui()
    _save_game()


func _activate_policy(policy_name: String) -> void:
    var policy_data := {
        "Образование": {"cost": 160, "upkeep": 12},
        "Инфраструктура": {"cost": 180, "upkeep": 18},
        "Общественные службы": {"cost": 140, "upkeep": 10}
    }
    if not policy_data.has(policy_name):
        return
    if bool(government_policies.get(policy_name, false)):
        _log("Программа «" + policy_name + "» уже действует.")
        return
    var cost := int(policy_data[policy_name]["cost"])
    if treasury < cost:
        _log("Недостаточно средств для запуска программы «" + policy_name + "».")
        return
    treasury -= cost
    government_policies[policy_name] = true
    _log("Запущена государственная программа «" + policy_name + "». Ежемесячное содержание: " + str(int(policy_data[policy_name]["upkeep"])) + ".")
    _refresh_policy_ui()
    _refresh_ui()
    _save_game()


func _refresh_policy_ui() -> void:
    if not is_instance_valid(policy_status_label):
        return
    var lines := ["Налоговая ставка: " + str(tax_rate) + "%", "Приоритет бюджета: " + budget_priority, "Активные программы:"]
    var any_active := false
    for policy_name in ["Образование", "Инфраструктура", "Общественные службы"]:
        if bool(government_policies.get(policy_name, false)):
            any_active = true
            lines.append("• " + policy_name + " — действует")
    if not any_active:
        lines.append("Пока нет активных программ.")
    lines.append("\nБонусы за месяц: образование +4 науки; инфраструктура +20 материалов; общественные службы +2 стабильности.")
    lines.append("Расходы на содержание: образование 12, инфраструктура 18, общественные службы 10.")
    policy_status_label.text = "\n".join(lines)


func _selected_diplomacy_target() -> String:
    if not is_instance_valid(diplomacy_target_picker):
        return ""
    return diplomacy_target_picker.get_item_text(diplomacy_target_picker.selected)


func _refresh_diplomacy_ui(_index: int = -1) -> void:
    if not is_instance_valid(diplomacy_status_label):
        return
    var target := _selected_diplomacy_target()
    if target == selected_country:
        for index in range(diplomacy_target_picker.item_count):
            if diplomacy_target_picker.get_item_text(index) != selected_country:
                diplomacy_target_picker.select(index)
                target = diplomacy_target_picker.get_item_text(index)
                break
    if target == selected_country:
        diplomacy_status_label.text = "Нет доступной страны для переговоров."
        return
    var relation := int(diplomacy_relations.get(target, 50))
    var trade_key := target + "|trade"
    var science_key := target + "|science"
    var status := "Отношения: " + str(relation) + "/100"
    status += "\nТорговля: " + ("активна" if bool(diplomacy_agreements.get(trade_key, false)) else "нет соглашения")
    status += "\nНаучный обмен: " + ("активен" if bool(diplomacy_agreements.get(science_key, false)) else "нет соглашения")
    var partner_state: Dictionary = country_states.get(target, _new_country_state(target))
    var partner_resources: Dictionary = partner_state.get("resources", {"Продовольствие": 500, "Энергия": 500, "Материалы": 500})
    status += "\nВаши запасы: П " + str(resources["Продовольствие"]) + " | Э " + str(resources["Энергия"]) + " | М " + str(resources["Материалы"])
    status += "\nЗапасы партнёра: П " + str(partner_resources.get("Продовольствие", 500)) + " | Э " + str(partner_resources.get("Энергия", 500)) + " | М " + str(partner_resources.get("Материалы", 500))
    diplomacy_status_label.text = status
    if is_instance_valid(resource_trade_quote_label) and is_instance_valid(resource_trade_picker):
        var selected_resource := resource_trade_picker.get_item_text(resource_trade_picker.selected)
        var stock := int(partner_resources.get(selected_resource, 500))
        var global_stock := _global_resource_stock(selected_resource)
        var prices := _resource_market_prices(stock, global_stock)
        resource_trade_quote_label.text = "Цена за 50 ед. «" + selected_resource + "»: покупка — " + str(prices["buy"]) + ", продажа — " + str(prices["sell"]) + " казны. Уровень цен: " + str(prices["index"]) + "% от обычного. Учитываются запасы партнёра и общий рынок."


func _global_resource_stock(resource_name: String) -> int:
    var total := 0
    var count := 0
    for country_name in country_states.keys():
        var state: Dictionary = country_states[country_name]
        var stock: Dictionary = state.get("resources", {})
        var amount := int(resources.get(resource_name, 500)) if str(country_name) == selected_country else int(stock.get(resource_name, 500))
        total += amount
        count += 1
    if count == 0:
        return int(resources.get(resource_name, 500))
    return roundi(float(total) / float(count))


func _resource_market_prices(partner_stock: int, global_stock: int = 500) -> Dictionary:
    var partner_pressure := (500.0 - float(partner_stock)) * 0.65
    var world_pressure := (500.0 - float(global_stock)) * 0.35
    var unit_price := clampf(1.0 + (partner_pressure + world_pressure) / 500.0, 0.5, 2.5)
    return {
        "buy": roundi(unit_price * 50.0),
        "sell": roundi(unit_price * 0.7 * 50.0),
        "index": roundi(unit_price * 100.0)
    }


func _diplomatic_dialogue() -> void:
    var target := _selected_diplomacy_target()
    if target.is_empty() or target == selected_country:
        _log("Выберите другую страну для дипломатического диалога.")
        return
    if int(diplomacy_relations.get(target, 50)) >= 100:
        _log("Отношения с государством «" + target + "» уже наилучшие.")
        return
    if treasury < 60:
        _log("Недостаточно средств для дипломатической миссии.")
        return
    treasury -= 60
    diplomacy_relations[target] = mini(100, int(diplomacy_relations.get(target, 50)) + 10)
    _log("Дипломатический диалог с государством «" + target + "» улучшил отношения.")
    _refresh_diplomacy_ui()
    _refresh_ui()
    _save_game()


func _sign_trade_agreement() -> void:
    var target := _selected_diplomacy_target()
    var key := target + "|trade"
    if target.is_empty() or target == selected_country:
        _log("Выберите другую страну для торгового соглашения.")
        return
    if int(diplomacy_relations.get(target, 50)) < 60:
        _log("Для торгового соглашения отношения должны быть не ниже 60.")
        return
    if bool(diplomacy_agreements.get(key, false)):
        _log("Торговое соглашение уже действует.")
        return
    if treasury < 180:
        _log("Недостаточно средств для заключения соглашения.")
        return
    treasury -= 180
    diplomacy_agreements[key] = true
    _log("Заключено торговое соглашение с «" + target + "». Доход увеличен на 40 каждый месяц.")
    _refresh_diplomacy_ui()
    _refresh_ui()
    _save_game()


func _trade_resource(buy: bool) -> void:
    var target := _selected_diplomacy_target()
    if target.is_empty() or target == selected_country:
        _log("Выберите страну — торгового партнёра.")
        return
    var trade_key := target + "|trade"
    if not bool(diplomacy_agreements.get(trade_key, false)):
        _log("Для торговли ресурсами сначала заключите торговое соглашение.")
        return
    var resource_name := resource_trade_picker.get_item_text(resource_trade_picker.selected)
    var partner_state: Dictionary = country_states.get(target, _new_country_state(target)).duplicate(true)
    var partner_resources: Dictionary = partner_state.get("resources", {"Продовольствие": 500, "Энергия": 500, "Материалы": 500}).duplicate(true)
    var local_stock := int(resources.get(resource_name, 0))
    var partner_stock := int(partner_resources.get(resource_name, 0))
    var prices := _resource_market_prices(partner_stock, _global_resource_stock(resource_name))
    var buy_cost := int(prices["buy"])
    var sell_revenue := int(prices["sell"])
    if buy:
        if treasury < buy_cost:
            _log("Недостаточно казны. Текущая цена партии: " + str(buy_cost) + ".")
            return
        if partner_stock < 50:
            _log("У торгового партнёра недостаточно выбранного ресурса.")
            return
        if local_stock > STORAGE_LIMIT - 50:
            _log("На складе недостаточно места для партии из 50 единиц.")
            return
        treasury -= buy_cost
        resources[resource_name] = local_stock + 50
        partner_resources[resource_name] = partner_stock - 50
        _log("Куплено 50 единиц ресурса «" + resource_name + "» у страны «" + target + "».")
    else:
        if local_stock < 50:
            _log("Недостаточно собственного ресурса для продажи партии.")
            return
        if partner_stock > STORAGE_LIMIT - 50:
            _log("У партнёра недостаточно места для этой партии.")
            return
        resources[resource_name] = local_stock - 50
        partner_resources[resource_name] = partner_stock + 50
        treasury += sell_revenue
        _log("Продано 50 единиц ресурса «" + resource_name + "» стране «" + target + "» за " + str(sell_revenue) + " казны.")
    partner_state["resources"] = partner_resources
    country_states[target] = partner_state
    _refresh_diplomacy_ui()
    _refresh_ui()
    _save_game()


func _sign_science_agreement() -> void:
    var target := _selected_diplomacy_target()
    var key := target + "|science"
    if target.is_empty() or target == selected_country:
        _log("Выберите другую страну для научного соглашения.")
        return
    if int(diplomacy_relations.get(target, 50)) < 55:
        _log("Для научного обмена отношения должны быть не ниже 55.")
        return
    if bool(diplomacy_agreements.get(key, false)):
        _log("Научное соглашение уже действует.")
        return
    if treasury < 150:
        _log("Недостаточно средств для научного соглашения.")
        return
    treasury -= 150
    diplomacy_agreements[key] = true
    _log("Начат научный обмен с «" + target + "». Наука увеличена на 3 каждый месяц.")
    _refresh_diplomacy_ui()
    _refresh_ui()
    _save_game()

func _research_technology(technology: String, cost: int) -> void:
    if bool(technologies.get(technology, false)):
        _log("Технология уже изучена: " + technology)
        return
    if science < cost:
        _log("Недостаточно научных очков для исследования: " + technology)
        return
    science -= cost
    technologies[technology] = true
    _log("Исследование завершено: " + technology)
    _refresh_ui()
    _save_game()

func _on_country_selected(index: int) -> void:
    _switch_country(str(country_picker.get_item_metadata(index)))
    _focus_country(selected_country)

func _switch_country(country: String) -> void:
    if country == selected_country:
        return
    _capture_current_country_state()
    selected_country = country
    _activate_country_state(selected_country)
    _select_in_country_picker(selected_country)
    _log("Выбрана страна: " + _country_title(selected_country))
    _update_country_highlight()
    _refresh_ui()
    _save_game()

func _select_in_country_picker(country: String) -> void:
    for index in range(country_picker.item_count):
        if str(country_picker.get_item_metadata(index)) == country:
            country_picker.select(index)
            return
    country_picker.add_item(_country_title(country))
    country_picker.set_item_metadata(country_picker.item_count - 1, country)
    country_picker.select(country_picker.item_count - 1)

func _build(kind: String, cost: int) -> void:
    if treasury < cost:
        _log("Недостаточно средств для строительства: " + kind)
        return
    var material_cost := _building_material_cost(kind)
    if int(resources["Материалы"]) < material_cost:
        _log("Недостаточно материалов для строительства: " + kind + ". Требуется: " + str(material_cost))
        return
    if kind == "Город" and not country_shapes.has(selected_country):
        _log("Не удалось определить место для города в этой стране.")
        return
    treasury -= cost
    resources["Материалы"] = int(resources["Материалы"]) - material_cost
    buildings[kind] = int(buildings.get(kind, 0)) + 1
    if kind == "Город":
        _place_city_marker()
    _log("Построено: " + kind + ". Использовано материалов: " + str(material_cost) + ". Теперь объектов: " + str(buildings[kind]))
    _refresh_ui()
    _save_game()

func _building_material_cost(kind: String) -> int:
    match kind:
        "Город":
            return 30
        "Завод":
            return 55
        "Электростанция":
            return 45
        "Научный центр":
            return 35
        "Нефтегазовый комплекс":
            return 70
        "Шахта":
            return 55
        "Ферма":
            return 25
        _:
            return 0

func _place_city_marker() -> void:
    var place := _new_city_place(selected_country)
    var city_name := "Новый город " + str(country_cities.size() + 1)
    var city := {"country": selected_country, "name": city_name, "population": 20000, "specialization": "Жилой", "level": 1, "latitude": place.y, "longitude": place.x}
    country_cities.append(city)
    city_sites.append(city.duplicate(true))
    _add_city_marker(city, city_sites.size())
    _refresh_city_panel()
    _log("Основан город: " + city_name + ", 20 тыс. жителей.")

# Spreads cities from the middle of the country outwards and keeps them on its territory.
func _new_city_place(country: String) -> Vector2:
    var shape: Dictionary = country_shapes[country]
    var center: Vector2 = shape["center"]
    var longitude_scale := cos(deg_to_rad(center.y))
    var home: Rect2 = shape["polygons"][0]["bounds"]
    for polygon in shape["polygons"]:
        if _point_in_polygon(center, polygon["rings"]):
            home = polygon["bounds"]
            break
    var widest_step := clampf(minf(home.size.x * longitude_scale, home.size.y) * 0.2, 0.02, 4.0)
    var taken: Array[Vector2] = []
    for site in city_sites:
        if str(site.get("country", "")) == country:
            taken.append(Vector2(float(site.get("longitude", 0.0)), float(site.get("latitude", 0.0))))
    # When the country is full, look again for a place between the cities.
    for step: float in [widest_step, widest_step * 0.5, widest_step * 0.25]:
        for index in range(300):
            var offset := Vector2.from_angle(index * 2.4) * step * sqrt(index)
            var place := center + Vector2(offset.x / longitude_scale, offset.y)
            var is_free := true
            for other in taken:
                if Vector2((place.x - other.x) * longitude_scale, place.y - other.y).length() < step * 0.8:
                    is_free = false
                    break
            if is_free and _point_in_polygons(place, shape["polygons"]):
                return place
    return center

func _add_city_marker(site: Dictionary, marker_number: int) -> void:
    var marker := Node3D.new()
    marker.name = "CityMarker_" + str(marker_number)
    var lat := float(site.get("latitude", 0.0))
    var lon := float(site.get("longitude", 0.0))
    marker.position = _geo_to_sphere(lon, lat) * 1.012
    var mesh_instance := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.03
    sphere.height = 0.06
    sphere.radial_segments = 12
    sphere.rings = 8
    mesh_instance.mesh = sphere
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(1.0, 0.72, 0.24)
    material.emission_enabled = true
    material.emission = Color(1.0, 0.42, 0.08)
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mesh_instance.material_override = material
    marker.add_child(mesh_instance)
    var label := Label3D.new()
    label.text = str(site.get("name", "Город " + str(marker_number)))
    # Lifted off the surface and shifted up on the screen, so the globe cannot hide it at any latitude.
    label.position = marker.position.normalized() * 0.06
    label.offset = Vector2(0.0, 36.0)
    label.font_size = 24
    label.pixel_size = 0.0018
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    label.modulate = Color(1.0, 0.88, 0.62)
    marker.add_child(label)
    globe.add_child(marker)
    city_markers.append(marker)

func _toggle_city_panel() -> void:
    _toggle_center_panel(city_panel)

func _on_city_selected(_index: int) -> void:
    _refresh_city_panel()

func _selected_city_index() -> int:
    if country_cities.is_empty() or not is_instance_valid(city_picker):
        return -1
    return clampi(city_picker.selected, 0, country_cities.size() - 1)

func _city_upgrade_cost(level: int) -> Dictionary:
    return {"treasury": 200 + level * 100, "materials": 60 + level * 40}

func _city_specialization_bonus_text(specialization: String, level: int) -> String:
    match specialization:
        "Промышленный":
            return "+" + str(20 * level) + " к доходу"
        "Научный":
            return "+" + str(2 * level) + " к науке"
        "Сельскохозяйственный":
            return "+" + str(20 * level) + " к продовольствию"
        _:
            return "+" + str(level) + " к стабильности"

func _refresh_city_panel() -> void:
    if not is_instance_valid(city_picker):
        return
    var previous := city_picker.selected
    city_picker.clear()
    for city in country_cities:
        city_picker.add_item(str(city.get("name", "Город")))
    if country_cities.is_empty():
        city_info_label.text = "В этой стране пока нет городов. Постройте город, чтобы управлять его населением и развитием."
        city_picker.disabled = true
        return
    city_picker.disabled = false
    city_picker.select(clampi(previous, 0, country_cities.size() - 1))
    var index := _selected_city_index()
    var city: Dictionary = country_cities[index]
    var level := int(city.get("level", 1))
    var specialization := str(city.get("specialization", "Жилой"))
    var bonus_text := _city_specialization_bonus_text(specialization, level)
    var development_text := ""
    if level < 5:
        var upgrade_cost := _city_upgrade_cost(level)
        development_text = "\nСледующий уровень: " + _city_specialization_bonus_text(specialization, level + 1) + "\nЦена улучшения: " + str(upgrade_cost["treasury"]) + " казны и " + str(upgrade_cost["materials"]) + " материалов"
    else:
        development_text = "\nГород достиг максимального уровня."
    city_info_label.text = "Город: " + str(city.get("name", "Город")) + "\nНаселение: " + _format_number(int(city.get("population", 20000))) + "\nУровень развития: " + str(level) + "/5\nСпециализация: " + specialization + "\n\nБонус в месяц: " + bonus_text + development_text
    for option_index in range(city_specialization_picker.item_count):
        if city_specialization_picker.get_item_text(option_index) == specialization:
            city_specialization_picker.select(option_index)
            break

func _apply_city_specialization() -> void:
    var index := _selected_city_index()
    if index < 0:
        _log("Сначала постройте город.")
        return
    country_cities[index]["specialization"] = city_specialization_picker.get_item_text(city_specialization_picker.selected)
    _log("Специализация города " + str(country_cities[index].get("name", "")) + " изменена.")
    _refresh_city_panel()
    _save_game()

func _rename_city() -> void:
    var index := _selected_city_index()
    var new_name := city_name_input.text.strip_edges()
    if index < 0 or new_name.is_empty():
        _log("Выберите город и введите новое название.")
        return
    var old_name := str(country_cities[index].get("name", ""))
    country_cities[index]["name"] = new_name
    for site_index in range(city_sites.size()):
        var site: Dictionary = city_sites[site_index]
        if str(site.get("country", "")) == selected_country and str(site.get("name", "")) == old_name and is_equal_approx(float(site.get("latitude", 0.0)), float(country_cities[index].get("latitude", 0.0))) and is_equal_approx(float(site.get("longitude", 0.0)), float(country_cities[index].get("longitude", 0.0))):
            city_sites[site_index]["name"] = new_name
            if site_index < city_markers.size() and is_instance_valid(city_markers[site_index]):
                var label := city_markers[site_index].get_child(1) as Label3D
                if is_instance_valid(label):
                    label.text = new_name
            break
    city_name_input.clear()
    _refresh_city_panel()
    _log("Город переименован: " + new_name + ".")
    _save_game()

func _upgrade_city() -> void:
    var index := _selected_city_index()
    if index < 0:
        _log("Сначала постройте город.")
        return
    var level := int(country_cities[index].get("level", 1))
    if level >= 5:
        _log("Город уже достиг максимального уровня.")
        return
    var upgrade_cost := _city_upgrade_cost(level)
    var treasury_cost := int(upgrade_cost["treasury"])
    var materials_cost := int(upgrade_cost["materials"])
    if treasury < treasury_cost or int(resources["Материалы"]) < materials_cost:
        _log("Для улучшения нужны " + str(treasury_cost) + " казны и " + str(materials_cost) + " материалов.")
        return
    treasury -= treasury_cost
    resources["Материалы"] = int(resources["Материалы"]) - materials_cost
    country_cities[index]["level"] = level + 1
    _log("Город улучшен до уровня " + str(level + 1) + ".")
    _refresh_city_panel()
    _refresh_ui()
    _save_game()

func _rebuild_city_markers() -> void:
    for marker in city_markers:
        if is_instance_valid(marker):
            marker.queue_free()
    city_markers.clear()
    for index in range(city_sites.size()):
        _add_city_marker(city_sites[index], index + 1)

func _zoom_in() -> void:
    camera.position.z = maxf(4.0, camera.position.z - 0.55)

func _zoom_out() -> void:
    camera.position.z = minf(12.0, camera.position.z + 0.55)

func _next_month() -> void:
    month += 1
    if month > 12:
        month = 1
        year += 1

    var cities: int = int(buildings["Город"])
    var factories: int = int(buildings["Завод"])
    var power_plants: int = int(buildings["Электростанция"])
    var labs: int = int(buildings["Научный центр"])
    var oil_gas_sites: int = int(buildings.get("Нефтегазовый комплекс", 0))
    var mines: int = int(buildings.get("Шахта", 0))
    var farms: int = int(buildings.get("Ферма", 0))

    var industrial_bonus: int = 25 if bool(technologies["Индустриализация"]) else 0
    var trade_income := 0
    var science_bonus := 0
    var policy_upkeep := 0
    var policy_science := 0
    var policy_materials := 0
    var policy_stability := 0
    var priority_upkeep := 0
    var priority_income_bonus := 0
    var priority_science_bonus := 0
    var priority_stability_bonus := 0
    match budget_priority:
        "Экономика":
            priority_income_bonus = 12
        "Наука":
            priority_upkeep = 15
            priority_science_bonus = 3
        "Общественные службы":
            priority_upkeep = 12
            priority_stability_bonus = 1
    if bool(government_policies.get("Образование", false)):
        policy_upkeep += 12
        policy_science += 4
    if bool(government_policies.get("Инфраструктура", false)):
        policy_upkeep += 18
        policy_materials += 20
    if bool(government_policies.get("Общественные службы", false)):
        policy_upkeep += 10
        policy_stability += 2
    for agreement_key in diplomacy_agreements.keys():
        if bool(diplomacy_agreements[agreement_key]):
            if str(agreement_key).ends_with("|trade"):
                trade_income += 40
            elif str(agreement_key).ends_with("|science"):
                science_bonus += 3
    var city_income_bonus := 0
    var city_science_bonus := 0
    var city_food_bonus := 0
    var city_stability_bonus := 0
    var city_population_growth := 0
    for city in country_cities:
        var level := int(city.get("level", 1))
        var growth := 250 + level * 50
        city["population"] = int(city.get("population", 20000)) + growth
        city_population_growth += growth
        match str(city.get("specialization", "Жилой")):
            "Промышленный": city_income_bonus += 20 * level
            "Научный": city_science_bonus += 2 * level
            "Сельскохозяйственный": city_food_bonus += 20 * level
            _: city_stability_bonus += level

    var base_income: int = 100 + cities * 65 + factories * 95 + power_plants * 15 + oil_gas_sites * 24 + mines * 16 + farms * 10 + _country_income_bonus() + industrial_bonus + trade_income + city_income_bonus
    var income: int = int(round(float(base_income) * (1.0 + float(tax_rate - 10) * 0.02))) + priority_income_bonus
    var upkeep: int = cities * 10 + factories * 24 + power_plants * 14 + labs * 18 + oil_gas_sites * 28 + mines * 22 + farms * 8 + policy_upkeep + priority_upkeep
    monthly_balance = income - upkeep
    treasury += monthly_balance
    var national_profile := _country_specialization()
    var research: int = 5 + labs * 12 + (5 if bool(technologies["Образование"]) else 0) + science_bonus + policy_science + priority_science_bonus + city_science_bonus + int(national_profile.get("science", 0))
    science += research
    var job_capacity := float(factories * 18000 + oil_gas_sites * 7000 + mines * 9000 + farms * 5000 + cities * 12000 + labs * 5000) * _job_scale(selected_country)
    var workforce := maxi(1, roundi(float(population) * 0.48))
    employment_rate = clampi(62 + int(job_capacity / float(workforce) * 22.0) + (5 if monthly_balance > 0 else -5) - (4 if tax_rate >= 20 else 0), 35, 96)
    if bool(technologies["Образование"]) or bool(government_policies.get("Образование", false)):
        education_level = mini(100, education_level + 1)
    education_level = mini(100, education_level + (1 if labs >= 2 else 0))
    var food_wellbeing := 8 if int(resources["Продовольствие"]) > 250 else (-12 if int(resources["Продовольствие"]) < 50 else 0)
    var energy_wellbeing := 5 if int(resources["Энергия"]) > 200 else (-8 if int(resources["Энергия"]) < 40 else 0)
    living_standard = clampi(35 + int(float(stability) * 0.25) + int(float(employment_rate) * 0.25) + int(float(education_level) * 0.12) + food_wellbeing + energy_wellbeing + (5 if monthly_balance > 100 else 0), 10, 95)
    migration_balance = clampi((living_standard - 50) * 18 + (employment_rate - 70) * 12, -1800, 1800)
    var natural_growth: int = 2500 + cities * 1800 + (1200 if bool(technologies["Городское планирование"]) else 0) + city_population_growth + int(national_profile.get("growth", 0))
    var population_growth: int = maxi(-1000, natural_growth + migration_balance)
    population = maxi(MIN_POPULATION, population + population_growth)

    var fuel_extraction: int = mini(int(natural_reserves.get("Топливо", 0)), oil_gas_sites * 45)
    var ore_extraction: int = mini(int(natural_reserves.get("Руды", 0)), mines * 35)
    var farmland_output: int = mini(int(natural_reserves.get("Плодородные земли", 0)), farms * 55)
    natural_reserves["Топливо"] = maxi(0, int(natural_reserves.get("Топливо", 0)) - fuel_extraction)
    natural_reserves["Руды"] = maxi(0, int(natural_reserves.get("Руды", 0)) - ore_extraction)
    # Arable land is a renewable production capacity, not a consumable deposit.
    var food_production: int = 15 + int(ceil(float(population) / 12000000.0)) + cities * 15 + city_food_bonus + int(national_profile.get("food", 0)) + farmland_output
    var food_consumption: int = 10 + int(ceil(float(population) / 12000000.0))
    var energy_production: int = 25 + power_plants * 100 + fuel_extraction + int(national_profile.get("energy", 0))
    var energy_consumption: int = 8 + cities * 5 + factories * 18 + labs * 10
    var materials_production: int = 20 + factories * 35 + ore_extraction + int(national_profile.get("materials", 0)) + policy_materials
    var materials_consumption: int = cities * 8 + power_plants * 12 + labs * 10
    _change_stock("Продовольствие", food_production - food_consumption)
    _change_stock("Энергия", energy_production - energy_consumption)
    _change_stock("Материалы", materials_production - materials_consumption)
    var resource_shortage := int(resources["Продовольствие"]) == 0 or int(resources["Энергия"]) == 0 or int(resources["Материалы"]) == 0

    if monthly_balance < 0:
        stability = maxi(0, stability - 2)
    elif monthly_balance > 100:
        stability = mini(100, stability + 1)
    if resource_shortage:
        stability = maxi(0, stability - 3)
    if policy_stability > 0:
        stability = mini(100, stability + policy_stability)
    if priority_stability_bonus > 0:
        stability = mini(100, stability + priority_stability_bonus)
    if city_stability_bonus > 0:
        stability = mini(100, stability + city_stability_bonus)
    if tax_rate >= 20:
        stability = maxi(0, stability - 1)
    elif tax_rate <= 5:
        stability = mini(100, stability + 1)

    _log("Итоги месяца: доход +" + str(income) + ", содержание -" + str(upkeep) + ", баланс " + str(monthly_balance) + ".")
    _log("Ресурсы: продовольствие " + _signed(food_production - food_consumption) + ", энергия " + _signed(energy_production - energy_consumption) + ", материалы " + _signed(materials_production - materials_consumption) + ".")
    if fuel_extraction + ore_extraction + farmland_output > 0:
        _log("Добыча: топливо " + str(fuel_extraction) + ", руда " + str(ore_extraction) + ", аграрный выпуск " + str(farmland_output) + ".")
    if resource_shortage:
        _log("Внимание: исчерпан один из стратегических ресурсов. Стабильность снизилась.")
    _log("Наука +" + str(research) + " | Население " + _signed(population_growth) + " | Миграция " + _signed(migration_balance) + ".")
    _log("Демография: занятость " + str(employment_rate) + "% | образование " + str(education_level) + "/100 | уровень жизни " + str(living_standard) + "/100.")
    if policy_upkeep > 0:
        _log("Государственные программы: содержание -" + str(policy_upkeep) + ".")
    _simulate_world_economy()
    _process_monthly_event()
    _check_campaign_objective()
    _refresh_policy_ui()
    _refresh_ui()
    _save_game()

func _change_stock(resource_name: String, amount: int) -> void:
    resources[resource_name] = clampi(int(resources[resource_name]) + amount, 0, STORAGE_LIMIT)

# Jobs per building are given for a country of one million people; facilities grow with the size of the country.
func _job_scale(country_name: String) -> float:
    return float(_new_country_state(country_name)["population"]) / 1000000.0

# Spending cannot push the treasury below zero, but it does not write off an existing debt either.
func _treasury_after(current: int, change: int) -> int:
    return maxi(mini(0, current), current + change)

func _simulate_world_economy() -> void:
    for known_country in MAIN_COUNTRIES:
        if not country_states.has(known_country):
            country_states[known_country] = _new_country_state(known_country)
    var country_names: Array = country_states.keys()
    for country_variant in country_names:
        var country_name := str(country_variant)
        if country_name == selected_country:
            continue
        var state: Dictionary = country_states[country_name]
        var state_buildings: Dictionary = state.get("buildings", {})
        var state_resources: Dictionary = state.get("resources", {"Продовольствие": 500, "Энергия": 500, "Материалы": 500})
        var cities := int(state_buildings.get("Город", 0))
        var factories := int(state_buildings.get("Завод", 0))
        var power_plants := int(state_buildings.get("Электростанция", 0))
        var labs := int(state_buildings.get("Научный центр", 0))
        var oil_gas_sites := int(state_buildings.get("Нефтегазовый комплекс", 0))
        var mines := int(state_buildings.get("Шахта", 0))
        var farms := int(state_buildings.get("Ферма", 0))
        var tax := int(state.get("tax_rate", 10))
        var base_income := 80 + cities * 50 + factories * 70 + power_plants * 12 + oil_gas_sites * 20 + mines * 14 + farms * 8 + (25 if bool(state.get("technologies", {}).get("Индустриализация", false)) else 0)
        var income := roundi(float(base_income) * (1.0 + float(tax - 10) * 0.02))
        var upkeep := cities * 10 + factories * 22 + power_plants * 13 + labs * 16 + oil_gas_sites * 26 + mines * 20 + farms * 7
        state["treasury"] = _treasury_after(int(state.get("treasury", 1200)), income - upkeep)
        state["science"] = int(state.get("science", 0)) + 3 + labs * 9 + (4 if bool(state.get("technologies", {}).get("Образование", false)) else 0)
        var deposits: Dictionary = state.get("natural_reserves", _country_natural_reserves(country_name)).duplicate(true)
        var fuel_output := mini(int(deposits.get("Топливо", 0)), oil_gas_sites * 40)
        var ore_output := mini(int(deposits.get("Руды", 0)), mines * 30)
        var farm_output := mini(int(deposits.get("Плодородные земли", 0)), farms * 45)
        var people := int(state.get("population", 1000000))
        deposits["Топливо"] = maxi(0, int(deposits.get("Топливо", 0)) - fuel_output)
        deposits["Руды"] = maxi(0, int(deposits.get("Руды", 0)) - ore_output)
        # Arable land remains available; farms do not exhaust the soil reserve.
        state["natural_reserves"] = deposits
        # As for the player, basic farming covers what the population eats: only the surplus reaches the stock.
        var food := int(state_resources.get("Продовольствие", 500)) + 2 + cities * 10 + farm_output
        var energy := int(state_resources.get("Энергия", 500)) + 20 + power_plants * 85 + fuel_output - 8 - cities * 4 - factories * 14 - labs * 8
        var materials := int(state_resources.get("Материалы", 500)) + 15 + factories * 28 + ore_output - cities * 7 - power_plants * 10 - labs * 8
        state_resources["Продовольствие"] = clampi(food, 0, STORAGE_LIMIT)
        state_resources["Энергия"] = clampi(energy, 0, STORAGE_LIMIT)
        state_resources["Материалы"] = clampi(materials, 0, STORAGE_LIMIT)
        state["resources"] = state_resources
        var state_stability := int(state.get("stability", 75))
        var job_capacity := float(factories * 18000 + oil_gas_sites * 7000 + mines * 9000 + farms * 5000 + cities * 12000 + labs * 5000) * _job_scale(country_name)
        var workforce := maxi(1, roundi(float(people) * 0.48))
        var employment := clampi(62 + int(job_capacity / float(workforce) * 22.0) + (4 if income >= upkeep else -5), 35, 96)
        var education := int(state.get("education_level", 50))
        if bool(state.get("government_policies", {}).get("Образование", false)) or bool(state.get("technologies", {}).get("Образование", false)):
            education = mini(100, education + 1)
        var wellbeing := clampi(35 + int(float(state_stability) * 0.25) + int(float(employment) * 0.25) + int(float(education) * 0.12) + (8 if food > 250 else (-12 if food < 50 else 0)), 10, 95)
        var migration := clampi((wellbeing - 50) * 18 + (employment - 70) * 12, -1800, 1800)
        var growth := maxi(-1000, roundi(float(people) * 0.00012) + cities * 900 + migration)
        state["population"] = maxi(MIN_POPULATION, people + growth)
        state["employment_rate"] = employment
        state["education_level"] = education
        state["living_standard"] = wellbeing
        state["migration_balance"] = migration
        if income < upkeep:
            state_stability -= 1
        if food <= 0 or energy <= 0 or materials <= 0:
            state_stability -= 2
        elif income - upkeep > 80:
            state_stability += 1
        state["stability"] = clampi(state_stability, 0, 100)
        country_states[country_name] = state


func _check_campaign_objective() -> void:
    if game_mode != "Кампания" or campaign_won:
        return
    var city_count := int(buildings.get("Город", 0))
    var tech_count := _technology_count()
    var achieved := city_count >= 3 and tech_count >= 2 and treasury >= 1500 and stability >= 60
    if achieved:
        campaign_won = true
        _log("ПОБЕДА: выполнены цели кампании! Вы развили три города, изучили две технологии и укрепили экономику.")
        if is_instance_valid(victory_panel):
            victory_panel.visible = true

func _campaign_objective_text() -> String:
    if game_mode != "Кампания":
        return "Песочница: свободная игра"
    if campaign_won:
        return "Кампания пройдена — можно продолжать развитие"
    return "Цели: города " + str(int(buildings.get("Город", 0))) + "/3 | технологии " + str(_technology_count()) + "/2\nказна " + _format_number(treasury) + "/" + _format_number(1500) + " | стабильность " + str(stability) + "%/60%"

func _process_monthly_event() -> void:
    if randi_range(1, 100) > 35:
        return
    var event_id := randi_range(0, 4)
    match event_id:
        0:
            _change_stock("Продовольствие", 80)
            _log("СОБЫТИЕ: удачный урожай. Запасы продовольствия увеличились на 80.")
        1:
            treasury += 100
            _log("СОБЫТИЕ: программа поддержки малого бизнеса принесла казне 100.")
        2:
            science += 15
            _log("СОБЫТИЕ: научный форум принёс 15 научных очков.")
        3:
            stability = mini(100, stability + 4)
            _log("СОБЫТИЕ: общественная инициатива повысила стабильность на 4.")
        4:
            var treasury_before := treasury
            treasury = _treasury_after(treasury, -70)
            _change_stock("Материалы", 35)
            _log("СОБЫТИЕ: обновление инфраструктуры. Расходы " + str(treasury_before - treasury) + ", материалы +35.")


func _country_specialization() -> Dictionary:
    match selected_country:
        "США":
            return {"name": "Финансовый центр", "description": "Усиленные доходы и дополнительное развитие науки.", "income": 45, "science": 2, "food": 0, "energy": 0, "materials": 0, "growth": 0}
        "Китай":
            return {"name": "Промышленная держава", "description": "Повышенное производство промышленных материалов.", "income": 40, "science": 0, "food": 0, "energy": 0, "materials": 20, "growth": 0}
        "Германия":
            return {"name": "Инженерный центр", "description": "Сильная инженерная база увеличивает выпуск энергии.", "income": 30, "science": 0, "food": 0, "energy": 15, "materials": 0, "growth": 0}
        "Япония":
            return {"name": "Научный центр", "description": "Дополнительные вложения в исследования.", "income": 30, "science": 3, "food": 0, "energy": 0, "materials": 0, "growth": 0}
        "Индия":
            return {"name": "Демографический потенциал", "description": "Ускоренный естественный прирост населения.", "income": 20, "science": 0, "food": 0, "energy": 0, "materials": 0, "growth": 1500}
        "Бразилия":
            return {"name": "Аграрный потенциал", "description": "Повышенное производство продовольствия.", "income": 20, "science": 0, "food": 25, "energy": 0, "materials": 0, "growth": 0}
        "Франция":
            return {"name": "Экономика услуг", "description": "Сбалансированные доходы и научное развитие.", "income": 25, "science": 2, "food": 0, "energy": 0, "materials": 0, "growth": 0}
        "Российская Федерация", "Russia":
            return {"name": "Ресурсная база", "description": "Дополнительное производство промышленных материалов.", "income": 15, "science": 0, "food": 0, "energy": 0, "materials": 20, "growth": 0}
        _:
            return {"name": "Смешанная экономика", "description": "Универсальная специализация без выраженных преимуществ.", "income": 15, "science": 1, "food": 5, "energy": 5, "materials": 5, "growth": 0}

func _country_income_bonus() -> int:
    return int(_country_specialization().get("income", 15))

func _refresh_ui() -> void:
    if is_instance_valid(treasury_label):
        treasury_label.text = "Казна: " + _format_number(treasury) + "   Наука: " + str(science)
        status_label.text = _country_title(selected_country) + "\n" + game_mode + " | " + _month_name(month) + " " + str(year) + " | Стабильность: " + str(stability) + "%"
        population_label.text = "Население: " + _format_number(population)
        economy_label.text = "Баланс за месяц: " + _signed(monthly_balance) + " | Технологии: " + str(_technology_count()) + "/3"
        resource_label.text = "Ресурсы: П " + str(resources["Продовольствие"]) + " | Э " + str(resources["Энергия"]) + " | М " + str(resources["Материалы"])
        objective_label.text = _campaign_objective_text()
    _refresh_policy_ui()
    _refresh_diplomacy_ui()
    _refresh_city_panel()
    if is_instance_valid(profile_info_label):
        var cities: int = int(buildings["Город"])
        var factories: int = int(buildings["Завод"])
        var power_plants: int = int(buildings["Электростанция"])
        var labs: int = int(buildings["Научный центр"])
        var industry_index: int = factories * 100 + power_plants * 80 + labs * 60
        var economy_index: int = treasury + factories * 95 + cities * 65 + power_plants * 15
        var national_profile := _country_specialization()
        profile_info_label.text = "Государство: " + _country_title(selected_country) + "\n" + "Национальная специализация: " + str(national_profile.get("name", "Смешанная экономика")) + "\n" + str(national_profile.get("description", "")) + "\n" + "Население: " + _format_number(population) + "\n" + "Занятость: " + str(employment_rate) + "% | Образование: " + str(education_level) + "/100\n" + "Уровень жизни: " + str(living_standard) + "/100 | Миграция/мес.: " + _signed(migration_balance) + "\n" + "Казна: " + _format_number(treasury) + " | Наука: " + str(science) + "\n\n" + "СТРАТЕГИЧЕСКИЕ РЕСУРСЫ\n" + "Продовольствие: " + str(resources["Продовольствие"]) + "\n" + "Энергия: " + str(resources["Энергия"]) + "\n" + "Материалы: " + str(resources["Материалы"]) + "\n\n" + "ИНФРАСТРУКТУРА\n" + "Города: " + str(cities) + " | Заводы: " + str(factories) + "\n" + "Электростанции: " + str(power_plants) + " | Научные центры: " + str(labs) + "\n" + "Добыча: НГК " + str(buildings.get("Нефтегазовый комплекс", 0)) + " | Шахты " + str(buildings.get("Шахта", 0)) + " | Фермы " + str(buildings.get("Ферма", 0)) + "\n" + "Запасы: топливо " + str(natural_reserves.get("Топливо", 0)) + " | руда " + str(natural_reserves.get("Руды", 0)) + " | земли " + str(natural_reserves.get("Плодородные земли", 0)) + "\n" + "Индекс промышленности: " + str(industry_index) + "\n" + "Игровой индекс экономики: " + str(economy_index) + "\n" + "Стабильность: " + str(stability) + "%"

func _signed(value: int) -> String:
    return ("+" if value >= 0 else "") + str(value)

func _technology_count() -> int:
    var count: int = 0
    for value in technologies.values():
        if bool(value):
            count += 1
    return count

func _format_number(value: int) -> String:
    var source := str(absi(value))
    var result := "-" if value < 0 else ""
    for i in range(source.length()):
        if i > 0 and (source.length() - i) % 3 == 0:
            result += " "
        result += source[i]
    return result

func _month_name(value: int) -> String:
    var names := ["", "Январь", "Февраль", "Март", "Апрель", "Май", "Июнь", "Июль", "Август", "Сентябрь", "Октябрь", "Ноябрь", "Декабрь"]
    return names[value]

func _capture_current_country_state() -> void:
    country_states[selected_country] = {
        "treasury": treasury,
        "science": science,
        "stability": stability,
        "population": population,
        "employment_rate": employment_rate,
        "education_level": education_level,
        "living_standard": living_standard,
        "migration_balance": migration_balance,
        "monthly_balance": monthly_balance,
        "buildings": buildings.duplicate(true),
        "technologies": technologies.duplicate(true),
        "resources": resources.duplicate(true),
        "natural_reserves": natural_reserves.duplicate(true),
        "diplomacy_relations": diplomacy_relations.duplicate(true),
        "diplomacy_agreements": diplomacy_agreements.duplicate(true),
        "government_policies": government_policies.duplicate(true),
        "tax_rate": tax_rate,
        "budget_priority": budget_priority,
        "cities": country_cities.duplicate(true)
    }

func _new_country_state(country_name: String) -> Dictionary:
    var starting_treasury := 1200
    var starting_population := 1000000
    var starting_stability := 82
    match country_name:
        "США", "United States of America":
            starting_treasury = 1550
            starting_population = 335000000
            starting_stability = 78
        "Китай":
            starting_treasury = 1450
            starting_population = 1410000000
            starting_stability = 86
        "Индия":
            starting_treasury = 1050
            starting_population = 1430000000
            starting_stability = 74
        "Бразилия":
            starting_treasury = 1050
            starting_population = 216000000
            starting_stability = 76
        "Германия":
            starting_treasury = 1350
            starting_population = 84000000
            starting_stability = 88
        "Япония":
            starting_treasury = 1300
            starting_population = 124000000
            starting_stability = 87
        "Франция":
            starting_treasury = 1250
            starting_population = 68000000
            starting_stability = 85
        "Российская Федерация", "Russia":
            starting_treasury = 1200
            starting_population = 146000000
            starting_stability = 82
        _:
            if country_shapes.has(country_name):
                starting_population = maxi(MIN_POPULATION, int(country_shapes[country_name]["population"]))
    return {
        "treasury": starting_treasury,
        "science": 0,
        "stability": starting_stability,
        "population": starting_population,
        "employment_rate": 72,
        "education_level": 50,
        "living_standard": 50,
        "migration_balance": 0,
        "monthly_balance": 0,
        "buildings": {"Город": 0, "Завод": 0, "Электростанция": 0, "Научный центр": 0, "Нефтегазовый комплекс": 0, "Шахта": 0, "Ферма": 0},
        "natural_reserves": _country_natural_reserves(country_name),
        "technologies": {"Индустриализация": false, "Образование": false, "Городское планирование": false},
        "resources": {"Продовольствие": 500, "Энергия": 500, "Материалы": 500},
        "diplomacy_relations": {},
        "diplomacy_agreements": {},
        "government_policies": {},
        "tax_rate": 10,
        "budget_priority": "Сбалансированный",
        "cities": []
    }

func _country_natural_reserves(country_name: String) -> Dictionary:
    match country_name:
        "Российская Федерация", "Russia":
            return {"Топливо": 4200, "Руды": 3600, "Плодородные земли": 2300}
        "США", "United States of America":
            return {"Топливо": 3900, "Руды": 3300, "Плодородные земли": 3100}
        "Китай":
            return {"Топливо": 2600, "Руды": 4200, "Плодородные земли": 2400}
        "Индия":
            return {"Топливо": 1700, "Руды": 2600, "Плодородные земли": 2800}
        "Бразилия":
            return {"Топливо": 1900, "Руды": 3500, "Плодородные земли": 3900}
        "Германия":
            return {"Топливо": 900, "Руды": 1800, "Плодородные земли": 1700}
        "Япония":
            return {"Топливо": 500, "Руды": 700, "Плодородные земли": 900}
        "Франция":
            return {"Топливо": 700, "Руды": 1200, "Плодородные земли": 1900}
        _:
            return {"Топливо": 1400, "Руды": 1600, "Плодородные земли": 1500}


func _activate_country_state(country_name: String) -> void:
    if not country_states.has(country_name):
        country_states[country_name] = _new_country_state(country_name)
    var state: Dictionary = country_states[country_name]
    treasury = int(state.get("treasury", 1200))
    science = int(state.get("science", 0))
    stability = int(state.get("stability", 82))
    population = int(state.get("population", 1000000))
    employment_rate = int(state.get("employment_rate", 72))
    education_level = int(state.get("education_level", 50))
    living_standard = int(state.get("living_standard", 50))
    migration_balance = int(state.get("migration_balance", 0))
    monthly_balance = int(state.get("monthly_balance", 0))
    var state_buildings: Dictionary = state.get("buildings", {})
    for key in buildings.keys():
        buildings[key] = int(state_buildings.get(key, 0))
    natural_reserves = state.get("natural_reserves", _country_natural_reserves(country_name)).duplicate(true)
    state["natural_reserves"] = natural_reserves.duplicate(true)
    var state_technologies: Dictionary = state.get("technologies", {})
    for key in technologies.keys():
        technologies[key] = bool(state_technologies.get(key, false))
    var state_resources: Dictionary = state.get("resources", {"Продовольствие": 500, "Энергия": 500, "Материалы": 500})
    for key in resources.keys():
        resources[key] = int(state_resources.get(key, 500))
    state["resources"] = resources.duplicate(true)
    diplomacy_relations = state.get("diplomacy_relations", {}).duplicate(true)
    diplomacy_agreements = state.get("diplomacy_agreements", {}).duplicate(true)
    government_policies = state.get("government_policies", {}).duplicate(true)
    tax_rate = int(state.get("tax_rate", 10))
    budget_priority = str(state.get("budget_priority", "Сбалансированный"))
    country_cities.clear()
    for city in state.get("cities", []):
        if city is Dictionary:
            country_cities.append(city.duplicate(true))
    _sync_government_pickers()
    _refresh_city_panel()

func _save_game(announce: bool = false) -> void:
    if not game_started:
        return
    _capture_current_country_state()
    var save := ConfigFile.new()
    save.set_value("world", "treasury", treasury)
    save.set_value("world", "science", science)
    save.set_value("world", "stability", stability)
    save.set_value("world", "population", population)
    save.set_value("world", "month", month)
    save.set_value("world", "year", year)
    save.set_value("world", "selected_country", selected_country)
    save.set_value("world", "game_mode", game_mode)
    save.set_value("world", "campaign_won", campaign_won)
    save.set_value("world", "tutorial_completed", tutorial_completed)
    save.set_value("world", "monthly_balance", monthly_balance)
    save.set_value("world", "buildings", buildings)
    save.set_value("world", "technologies", technologies)
    save.set_value("world", "city_sites", city_sites)
    save.set_value("world", "country_states", country_states)
    var result := save.save(save_path)
    if result != OK:
        _log("Не удалось сохранить игру. Код ошибки: " + str(result))
    elif announce:
        _log("Игра сохранена.")

func _load_game() -> void:
    var save := ConfigFile.new()
    var result := save.load(save_path)
    if result != OK:
        _log("Сохранение не найдено.")
        return

    game_started = true
    treasury = int(save.get_value("world", "treasury", treasury))
    science = int(save.get_value("world", "science", science))
    stability = int(save.get_value("world", "stability", stability))
    population = int(save.get_value("world", "population", population))
    month = int(save.get_value("world", "month", month))
    year = int(save.get_value("world", "year", year))
    selected_country = str(save.get_value("world", "selected_country", selected_country))
    game_mode = str(save.get_value("world", "game_mode", "Песочница"))
    campaign_won = bool(save.get_value("world", "campaign_won", false))
    tutorial_completed = bool(save.get_value("world", "tutorial_completed", false))
    monthly_balance = int(save.get_value("world", "monthly_balance", monthly_balance))
    var saved_technologies: Dictionary = save.get_value("world", "technologies", technologies)
    for key in technologies.keys():
        technologies[key] = bool(saved_technologies.get(key, false))
    var saved_buildings: Dictionary = save.get_value("world", "buildings", buildings)
    for key in buildings.keys():
        buildings[key] = int(saved_buildings.get(key, 0))
    var saved_country_states: Dictionary = save.get_value("world", "country_states", {})
    country_states = saved_country_states.duplicate(true)
    if country_states.is_empty():
        # Migrate saves created before countries had separate economies.
        country_states[selected_country] = {
            "treasury": treasury,
            "science": science,
            "stability": stability,
            "population": population,
            "employment_rate": employment_rate,
            "education_level": education_level,
            "living_standard": living_standard,
            "migration_balance": migration_balance,
            "monthly_balance": monthly_balance,
            "buildings": buildings.duplicate(true),
            "technologies": technologies.duplicate(true),
            "resources": resources.duplicate(true),
            "diplomacy_relations": {},
            "diplomacy_agreements": {},
            "government_policies": {},
            "tax_rate": 10,
            "budget_priority": "Сбалансированный",
            "cities": []
        }
    _activate_country_state(selected_country)
    var saved_city_sites: Array = save.get_value("world", "city_sites", [])
    city_sites.clear()
    for site in saved_city_sites:
        if site is Dictionary:
            city_sites.append(site)
    _rebuild_city_markers()
    _show_current_country()
    _log("Сохранение загружено.")

# Brings the globe, the list and the panels in line with the country that has just become current.
func _show_current_country() -> void:
    _select_in_country_picker(selected_country)
    _update_country_highlight()
    _focus_country(selected_country)
    _refresh_ui()

func _start_new_game(mode: String) -> void:
    game_started = true
    game_mode = mode
    campaign_won = false
    _close_center_panels()
    selected_country = menu_country_picker.get_item_text(menu_country_picker.selected)
    month = 1
    year = 2026
    country_states.clear()
    city_sites.clear()
    _rebuild_city_markers()
    _activate_country_state(selected_country)
    _show_current_country()
    main_menu_panel.visible = false
    _log("Начата новая игра: " + game_mode + ". Страна: " + selected_country + ".")
    if not tutorial_completed:
        _show_tutorial()
    _save_game()


func _continue_game() -> void:
    _load_game()
    main_menu_panel.visible = false
    _log("Продолжена сохранённая игра: " + game_mode + ".")


func _show_main_menu() -> void:
    continue_button.visible = game_started
    main_menu_panel.visible = true


# There is a single save slot, so a new game erases the current one: ask first.
func _request_new_game(mode: String) -> void:
    pending_game_mode = mode
    if not game_started:
        _start_new_game(mode)
        return
    new_game_dialog.dialog_text = "Текущая игра будет стёрта: " + _country_title(selected_country) + ", " + _month_name(month) + " " + str(year) + ". Начать новую?"
    new_game_dialog.popup_centered()


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        _go_back()


# The Android back button closes whatever is open; the game itself is left only from the main menu.
func _go_back() -> void:
    var popups := get_viewport().get_embedded_subwindows() # Drop-down lists and the confirmation dialog.
    if not popups.is_empty():
        popups.back().hide()
    elif tutorial_panel.visible:
        _finish_tutorial()
    elif victory_panel.visible:
        victory_panel.visible = false
    elif main_menu_panel.visible:
        get_tree().quit()
    elif not _close_center_panels():
        _show_main_menu()


func _log(message: String) -> void:
    log_lines.append("• " + message)
    if log_lines.size() > LOG_LIMIT:
        log_lines = log_lines.slice(-LOG_LIMIT)
    if is_instance_valid(log_label):
        log_label.text = "\n".join(log_lines)

# Only presses that no panel or button has taken get here, so they belong to the globe.
func _unhandled_input(event: InputEvent) -> void:
    if event.device == InputEvent.DEVICE_ID_EMULATION:
        return # A mouse event that Godot derives from a touch; the touch itself is handled already.
    if event is InputEventScreenTouch and event.pressed:
        touch_points[event.index] = event.position
        if touch_points.size() == 1:
            _begin_globe_press(event.position)
        else:
            dragging = false
            press_moved = true
            pinch_distance = _touch_spread()
    elif event is InputEventMouseButton and event.pressed:
        match event.button_index:
            MOUSE_BUTTON_LEFT:
                _begin_globe_press(event.position)
            MOUSE_BUTTON_WHEEL_UP:
                _zoom_in()
            MOUSE_BUTTON_WHEEL_DOWN:
                _zoom_out()

# A gesture that has started on the globe is followed here, so it does not break off over a panel.
func _input(event: InputEvent) -> void:
    if event.device == InputEvent.DEVICE_ID_EMULATION:
        return
    if event is InputEventScreenDrag and touch_points.has(event.index):
        touch_points[event.index] = event.position
        if touch_points.size() >= 2:
            var spread := _touch_spread()
            camera.position.z = clampf(camera.position.z - (spread - pinch_distance) * 0.012, 4.0, 12.0)
            pinch_distance = spread
        else:
            _drag_globe(event.position, event.relative)
    elif event is InputEventScreenTouch and not event.pressed and touch_points.has(event.index):
        touch_points.erase(event.index)
        if touch_points.is_empty():
            _end_globe_press(event.position, event.canceled)
        else:
            # The finger that stays after a pinch goes on rotating the globe.
            dragging = touch_points.size() == 1
            pinch_distance = _touch_spread()
    elif event is InputEventMouseMotion:
        _drag_globe(event.position, event.relative)
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
        _end_globe_press(event.position, event.canceled)

func _begin_globe_press(screen_position: Vector2) -> void:
    if globe_tween:
        globe_tween.kill()
    dragging = true
    press_position = screen_position
    press_moved = false

func _drag_globe(screen_position: Vector2, relative: Vector2) -> void:
    if not dragging:
        return
    if screen_position.distance_to(press_position) > 12.0:
        press_moved = true
    if press_moved:
        # The surface follows the finger at any zoom and latitude: parallels are shorter near the poles.
        var angle := _globe_units_per_pixel() / GLOBE_RADIUS
        _turn_globe(globe_yaw + relative.x * angle / maxf(cos(globe_pitch), 0.25), globe_pitch + relative.y * angle)

func _end_globe_press(screen_position: Vector2, canceled: bool) -> void:
    if dragging and not press_moved and not canceled:
        _select_country_at(screen_position)
    dragging = false

func _touch_spread() -> float:
    var points: Array = touch_points.values()
    return points[0].distance_to(points[1]) if points.size() >= 2 else 0.0

func _turn_globe(yaw: float, pitch: float) -> void:
    globe_yaw = wrapf(yaw, -PI, PI)
    globe_pitch = clampf(pitch, -1.4, 1.4)
    globe.basis = Basis(Vector3.RIGHT, globe_pitch) * Basis(Vector3.UP, globe_yaw)

func _focus_country(country: String) -> void:
    if not country_shapes.has(country):
        return
    var center: Vector2 = country_shapes[country]["center"]
    var target := Vector2(globe_yaw + angle_difference(globe_yaw, -deg_to_rad(center.x)), deg_to_rad(center.y))
    if globe_tween:
        globe_tween.kill()
    globe_tween = create_tween().set_trans(Tween.TRANS_SINE)
    globe_tween.tween_method(func(angles: Vector2): _turn_globe(angles.x, angles.y), Vector2(globe_yaw, globe_pitch), target, 0.6)

# Size of one canvas pixel on the part of the globe that is closest to the camera.
func _globe_units_per_pixel() -> float:
    return 2.0 * tan(deg_to_rad(camera.fov * 0.5)) * (camera.position.z - GLOBE_RADIUS) / get_viewport().get_visible_rect().size.y

func _select_country_at(screen_position: Vector2) -> void:
    var country := _find_country_at(screen_position)
    if not country.is_empty():
        _switch_country(country)

func _update_country_highlight() -> void:
    if is_instance_valid(country_highlight):
        country_highlight.queue_free()
        country_highlight = null
    if not country_shapes.has(selected_country):
        return
    country_highlight = MeshInstance3D.new()
    country_highlight.name = "SelectedCountryHighlight"
    country_highlight.mesh = _outline_mesh([country_shapes[selected_country]], 1.006)
    country_highlight.material_override = _line_material(Color(1.0, 0.68, 0.12, 1.0))
    globe.add_child(country_highlight)

func _find_country_at(screen_position: Vector2) -> String:
    var inverse := globe.global_transform.affine_inverse()
    var ray_origin := inverse * camera.project_ray_origin(screen_position)
    var ray_direction := inverse.basis * camera.project_ray_normal(screen_position)
    var a := ray_direction.dot(ray_direction)
    var b := 2.0 * ray_origin.dot(ray_direction)
    var c := ray_origin.dot(ray_origin) - GLOBE_RADIUS * GLOBE_RADIUS
    var discriminant := b * b - 4.0 * a * c
    if discriminant < 0.0:
        return ""
    var distance := (-b - sqrt(discriminant)) / (2.0 * a)
    if distance < 0.0:
        return ""
    var hit := (ray_origin + ray_direction * distance).normalized()
    var place := Vector2(rad_to_deg(atan2(hit.x, hit.z)), rad_to_deg(asin(clampf(hit.y, -1.0, 1.0))))
    # A fingertip is not precise: accept a miss of a few pixels, or small islands could not be picked.
    return _country_at(place, rad_to_deg(8.0 * _globe_units_per_pixel() / GLOBE_RADIUS))

# The country that contains the point (longitude, latitude), or the nearest one within the tolerance in degrees.
func _country_at(place: Vector2, tolerance: float) -> String:
    var nearest_country := ""
    var nearest_distance := tolerance
    var reach := Vector2(tolerance / maxf(cos(deg_to_rad(place.y)), 0.05), tolerance)
    for country in country_shapes:
        for polygon in country_shapes[country]["polygons"]:
            if not polygon["bounds"].grow_individual(reach.x, reach.y, reach.x, reach.y).has_point(place):
                continue
            if _point_in_polygon(place, polygon["rings"]):
                return country
            var distance := _distance_to_ring(place, polygon["rings"][0])
            if distance < nearest_distance:
                nearest_distance = distance
                nearest_country = country
    return nearest_country

func _point_in_polygons(place: Vector2, polygons: Array) -> bool:
    for polygon in polygons:
        if polygon["bounds"].has_point(place) and _point_in_polygon(place, polygon["rings"]):
            return true
    return false

# The first ring is the outline, the others are holes such as Lesotho inside South Africa.
func _point_in_polygon(place: Vector2, rings: Array) -> bool:
    if not _point_in_ring(place, rings[0]):
        return false
    for hole_index in range(1, rings.size()):
        if _point_in_ring(place, rings[hole_index]):
            return false
    return true

func _distance_to_ring(place: Vector2, ring: PackedVector2Array) -> float:
    var longitude_scale := Vector2(cos(deg_to_rad(place.y)), 1.0)
    var nearest := INF
    for index in range(1, ring.size()):
        var closest := Geometry2D.get_closest_point_to_segment(place, ring[index - 1], ring[index])
        nearest = minf(nearest, ((place - closest) * longitude_scale).length_squared())
    return sqrt(nearest)

# The map is already cut along the 180th meridian, so longitudes can be compared as they are.
func _point_in_ring(place: Vector2, ring: PackedVector2Array) -> bool:
    var inside := false
    var previous := ring[ring.size() - 1]
    for current in ring:
        if (previous.y > place.y) != (current.y > place.y):
            if place.x < (current.x - previous.x) * (place.y - previous.y) / (current.y - previous.y) + previous.x:
                inside = not inside
        previous = current
    return inside
