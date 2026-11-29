extends Node3D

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
var log_label: RichTextLabel
var globe: MeshInstance3D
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
var main_menu_panel: PanelContainer
var menu_country_picker: OptionButton
var continue_button: Button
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
    _load_game()
    _update_country_highlight()
    _refresh_ui()
    _create_main_menu()
    _log("WORLD DOMINION готова. Выберите режим игры.")

func _make_world() -> void:
    var sphere := SphereMesh.new()
    sphere.radius = 2.4
    sphere.height = 4.8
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
    camera.position = Vector3(0, 0.7, 7.8)
    camera.look_at(Vector3.ZERO)
    camera.current = true
    add_child(camera)

    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-28, -35, 0)
    light.light_energy = 1.35
    add_child(light)

    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.16, 0.23, 0.34)
    environment.ambient_light_energy = 0.65
    env.environment = environment
    add_child(env)


func _load_country_borders() -> void:
    var file := FileAccess.open("res://data/world_countries.geojson", FileAccess.READ)
    if file == null:
        _log("Геоданные пока недоступны.")
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    if not parsed is Dictionary or not parsed.has("features"):
        _log("Не удалось прочитать географические данные.")
        return

    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_LINES)
    var segment_count: int = 0
    for feature in parsed["features"]:
        var geometry: Dictionary = feature.get("geometry", {})
        var geometry_type: String = str(geometry.get("type", ""))
        var coordinates: Variant = geometry.get("coordinates", [])
        var polygons: Array = []
        if geometry_type == "Polygon":
            polygons.append(coordinates)
        elif geometry_type == "MultiPolygon":
            polygons = coordinates
        for polygon in polygons:
            if not polygon is Array:
                continue
            for ring in polygon:
                if not ring is Array or ring.size() < 2:
                    continue
                var previous: Array = ring[0]
                for point_index in range(1, ring.size()):
                    var current: Array = ring[point_index]
                    var lon_a: float = float(previous[0])
                    var lon_b: float = float(current[0])
                    if absf(lon_a - lon_b) < 180.0:
                        surface.add_vertex(_geo_to_sphere(lon_a, float(previous[1])))
                        surface.add_vertex(_geo_to_sphere(lon_b, float(current[1])))
                        segment_count += 1
                    previous = current

    if segment_count == 0:
        _log("Границы стран не найдены в геоданных.")
        return
    borders = MeshInstance3D.new()
    borders.name = "CountryBorders"
    borders.mesh = surface.commit()
    var border_material := StandardMaterial3D.new()
    border_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    border_material.albedo_color = Color(0.35, 0.82, 0.92, 0.9)
    border_material.no_depth_test = false
    borders.material_override = border_material
    globe.add_child(borders)
    _log("Загружены границы стран: " + str(parsed["features"].size()) + " географических объектов.")

func _geo_to_sphere(longitude: float, latitude: float) -> Vector3:
    var lon: float = deg_to_rad(longitude)
    var lat: float = deg_to_rad(latitude)
    var radius: float = 2.412
    return Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon)) * radius

func _make_interface() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(root)
    interface_root = root

    var header := PanelContainer.new()
    header.position = Vector2(18, 16)
    header.size = Vector2(490, 208)
    root.add_child(header)
    var header_box := VBoxContainer.new()
    header.add_child(header_box)
    var title := Label.new()
    title.text = "WORLD DOMINION"
    title.add_theme_font_size_override("font_size", 27)
    header_box.add_child(title)
    treasury_label = Label.new()
    header_box.add_child(treasury_label)
    status_label = Label.new()
    header_box.add_child(status_label)
    population_label = Label.new()
    header_box.add_child(population_label)
    economy_label = Label.new()
    header_box.add_child(economy_label)
    resource_label = Label.new()
    header_box.add_child(resource_label)
    objective_label = Label.new()
    objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    objective_label.add_theme_font_size_override("font_size", 13)
    header_box.add_child(objective_label)

    var controls := PanelContainer.new()
    controls.anchor_left = 1.0
    controls.anchor_right = 1.0
    controls.offset_left = -310
    controls.offset_right = -18
    controls.offset_top = 16
    controls.offset_bottom = 520
    root.add_child(controls)
    var controls_scroll := ScrollContainer.new()
    controls_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    controls.add_child(controls_scroll)
    var box := VBoxContainer.new()
    box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    controls_scroll.add_child(box)
    var country_title := Label.new()
    country_title.text = "УПРАВЛЕНИЕ СТРАНОЙ"
    country_title.add_theme_font_size_override("font_size", 18)
    box.add_child(country_title)

    country_picker = OptionButton.new()
    for country in ["Российская Федерация", "США", "Китай", "Индия", "Бразилия", "Германия", "Япония", "Франция"]:
        country_picker.add_item(country)
    country_picker.item_selected.connect(_on_country_selected)
    box.add_child(country_picker)

    var cities_button := Button.new()
    cities_button.text = "УПРАВЛЕНИЕ ГОРОДАМИ"
    cities_button.pressed.connect(_toggle_city_panel)
    box.add_child(cities_button)

    var profile_button := Button.new()
    profile_button.text = "ПРОФИЛЬ ГОСУДАРСТВА"
    profile_button.pressed.connect(_toggle_country_profile)
    box.add_child(profile_button)

    _add_build_button(box, "Город — 300", "Город", 300)
    _add_build_button(box, "Завод — 250", "Завод", 250)
    _add_build_button(box, "Электростанция — 220", "Электростанция", 220)
    _add_build_button(box, "Научный центр — 350", "Научный центр", 350)
    var resource_title := Label.new()
    resource_title.text = "ДОБЫЧА И СЕЛЬСКОЕ ХОЗЯЙСТВО"
    resource_title.add_theme_font_size_override("font_size", 16)
    box.add_child(resource_title)
    _add_build_button(box, "Нефтегазовый комплекс — 420", "Нефтегазовый комплекс", 420)
    _add_build_button(box, "Шахта — 320", "Шахта", 320)
    _add_build_button(box, "Ферма — 180", "Ферма", 180)

    var tech_title := Label.new()
    tech_title.text = "ИССЛЕДОВАНИЯ"
    tech_title.add_theme_font_size_override("font_size", 17)
    box.add_child(tech_title)
    _add_tech_button(box, "Индустриализация — 40 науки", "Индустриализация", 40)
    _add_tech_button(box, "Образование — 55 науки", "Образование", 55)
    _add_tech_button(box, "Городское планирование — 65 науки", "Городское планирование", 65)

    var next_button := Button.new()
    next_button.text = "ЗАВЕРШИТЬ МЕСЯЦ  →"
    next_button.custom_minimum_size = Vector2(0, 48)
    next_button.pressed.connect(_next_month)
    box.add_child(next_button)

    var save_button := Button.new()
    save_button.text = "СОХРАНИТЬ ИГРУ"
    save_button.pressed.connect(_save_game)
    box.add_child(save_button)

    var load_button := Button.new()
    load_button.text = "ЗАГРУЗИТЬ СОХРАНЕНИЕ"
    load_button.pressed.connect(_load_game)
    box.add_child(load_button)

    var diplomacy_button := Button.new()
    diplomacy_button.text = "ДИПЛОМАТИЯ И СОГЛАШЕНИЯ"
    diplomacy_button.pressed.connect(_toggle_diplomacy_panel)
    box.add_child(diplomacy_button)

    var policy_button := Button.new()
    policy_button.text = "ГОСУДАРСТВЕННЫЕ ПРОГРАММЫ"
    policy_button.pressed.connect(_toggle_policy_panel)
    box.add_child(policy_button)

    var menu_button := Button.new()
    menu_button.text = "ГЛАВНОЕ МЕНЮ"
    menu_button.pressed.connect(_show_main_menu)
    box.add_child(menu_button)

    diplomacy_panel = PanelContainer.new()
    diplomacy_panel.position = Vector2(330, 175)
    diplomacy_panel.size = Vector2(560, 500)
    diplomacy_panel.visible = false
    root.add_child(diplomacy_panel)
    var diplomacy_box := VBoxContainer.new()
    diplomacy_box.add_theme_constant_override("separation", 10)
    diplomacy_panel.add_child(diplomacy_box)
    var diplomacy_title := Label.new()
    diplomacy_title.text = "МЕЖДУНАРОДНЫЕ ОТНОШЕНИЯ"
    diplomacy_title.add_theme_font_size_override("font_size", 22)
    diplomacy_box.add_child(diplomacy_title)
    var diplomacy_description := Label.new()
    diplomacy_description.text = "Развивайте связи, заключайте торговые и научные соглашения."
    diplomacy_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    diplomacy_box.add_child(diplomacy_description)
    diplomacy_target_picker = OptionButton.new()
    for country in ["Российская Федерация", "США", "Китай", "Индия", "Бразилия", "Германия", "Япония", "Франция"]:
        diplomacy_target_picker.add_item(country)
    diplomacy_target_picker.item_selected.connect(_refresh_diplomacy_ui)
    diplomacy_box.add_child(diplomacy_target_picker)
    diplomacy_status_label = Label.new()
    diplomacy_box.add_child(diplomacy_status_label)
    var dialogue_button := Button.new()
    dialogue_button.text = "УСТАНОВИТЬ ДИАЛОГ — 60"
    dialogue_button.pressed.connect(_diplomatic_dialogue)
    diplomacy_box.add_child(dialogue_button)
    var trade_button := Button.new()
    trade_button.text = "ТОРГОВОЕ СОГЛАШЕНИЕ — 180"
    trade_button.pressed.connect(_sign_trade_agreement)
    diplomacy_box.add_child(trade_button)
    var science_button := Button.new()
    science_button.text = "НАУЧНЫЙ ОБМЕН — 150"
    science_button.pressed.connect(_sign_science_agreement)
    diplomacy_box.add_child(science_button)
    var resource_trade_title := Label.new()
    resource_trade_title.text = "ТОРГОВЛЯ РЕСУРСАМИ"
    resource_trade_title.add_theme_font_size_override("font_size", 17)
    diplomacy_box.add_child(resource_trade_title)
    var resource_trade_description := Label.new()
    resource_trade_description.text = "При активном торговом соглашении можно покупать и продавать партии по 50 единиц."
    resource_trade_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    diplomacy_box.add_child(resource_trade_description)
    resource_trade_picker = OptionButton.new()
    for resource_name in ["Продовольствие", "Энергия", "Материалы"]:
        resource_trade_picker.add_item(resource_name)
    resource_trade_picker.item_selected.connect(_refresh_diplomacy_ui)
    diplomacy_box.add_child(resource_trade_picker)
    resource_trade_quote_label = Label.new()
    resource_trade_quote_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    diplomacy_box.add_child(resource_trade_quote_label)
    var buy_resource_button := Button.new()
    buy_resource_button.text = "КУПИТЬ 50"
    buy_resource_button.pressed.connect(_trade_resource.bind(true))
    diplomacy_box.add_child(buy_resource_button)
    var sell_resource_button := Button.new()
    sell_resource_button.text = "ПРОДАТЬ 50"
    sell_resource_button.pressed.connect(_trade_resource.bind(false))
    diplomacy_box.add_child(sell_resource_button)
    var close_diplomacy := Button.new()
    close_diplomacy.text = "ЗАКРЫТЬ"
    close_diplomacy.pressed.connect(_toggle_diplomacy_panel)
    diplomacy_box.add_child(close_diplomacy)

    policy_panel = PanelContainer.new()
    policy_panel.position = Vector2(330, 175)
    policy_panel.size = Vector2(560, 390)
    policy_panel.visible = false
    root.add_child(policy_panel)
    var policy_box := VBoxContainer.new()
    policy_box.add_theme_constant_override("separation", 10)
    policy_panel.add_child(policy_box)
    var policy_title := Label.new()
    policy_title.text = "ГОСУДАРСТВЕННЫЕ ПРОГРАММЫ"
    policy_title.add_theme_font_size_override("font_size", 22)
    policy_box.add_child(policy_title)
    var policy_description := Label.new()
    policy_description.text = "Единовременное финансирование запускает постоянную программу с ежемесячными расходами и бонусами."
    policy_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    policy_box.add_child(policy_description)
    policy_status_label = Label.new()
    policy_box.add_child(policy_status_label)
    var tax_title := Label.new()
    tax_title.text = "НАЛОГОВАЯ СТАВКА"
    policy_box.add_child(tax_title)
    tax_picker = OptionButton.new()
    for rate in [5, 10, 15, 20, 25]:
        tax_picker.add_item(str(rate) + "%")
    tax_picker.select(1)
    policy_box.add_child(tax_picker)
    var priority_title := Label.new()
    priority_title.text = "ПРИОРИТЕТ БЮДЖЕТА"
    policy_box.add_child(priority_title)
    priority_picker = OptionButton.new()
    for priority in ["Сбалансированный", "Экономика", "Наука", "Общественные службы"]:
        priority_picker.add_item(priority)
    priority_picker.select(0)
    policy_box.add_child(priority_picker)
    var apply_government_button := Button.new()
    apply_government_button.text = "ПРИМЕНИТЬ НАЛОГИ И БЮДЖЕТ"
    apply_government_button.pressed.connect(_apply_government_settings)
    policy_box.add_child(apply_government_button)
    var education_policy_button := Button.new()
    education_policy_button.text = "ОБРАЗОВАНИЕ — запуск 160"
    education_policy_button.pressed.connect(_activate_policy.bind("Образование"))
    policy_box.add_child(education_policy_button)
    var infrastructure_policy_button := Button.new()
    infrastructure_policy_button.text = "ИНФРАСТРУКТУРА — запуск 180"
    infrastructure_policy_button.pressed.connect(_activate_policy.bind("Инфраструктура"))
    policy_box.add_child(infrastructure_policy_button)
    var public_services_policy_button := Button.new()
    public_services_policy_button.text = "ОБЩЕСТВЕННЫЕ СЛУЖБЫ — запуск 140"
    public_services_policy_button.pressed.connect(_activate_policy.bind("Общественные службы"))
    policy_box.add_child(public_services_policy_button)
    var close_policy_button := Button.new()
    close_policy_button.text = "ЗАКРЫТЬ"
    close_policy_button.pressed.connect(_toggle_policy_panel)
    policy_box.add_child(close_policy_button)

    city_panel = PanelContainer.new()
    city_panel.position = Vector2(300, 120)
    city_panel.size = Vector2(620, 500)
    city_panel.visible = false
    root.add_child(city_panel)
    var city_box := VBoxContainer.new()
    city_box.add_theme_constant_override("separation", 9)
    city_panel.add_child(city_box)
    var city_title := Label.new()
    city_title.text = "УПРАВЛЕНИЕ ГОРОДАМИ"
    city_title.add_theme_font_size_override("font_size", 22)
    city_box.add_child(city_title)
    city_picker = OptionButton.new()
    city_picker.item_selected.connect(_on_city_selected)
    city_box.add_child(city_picker)
    city_info_label = Label.new()
    city_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    city_box.add_child(city_info_label)
    var specialization_title := Label.new()
    specialization_title.text = "СПЕЦИАЛИЗАЦИЯ ГОРОДА"
    city_box.add_child(specialization_title)
    city_specialization_picker = OptionButton.new()
    for specialization in ["Жилой", "Промышленный", "Научный", "Сельскохозяйственный"]:
        city_specialization_picker.add_item(specialization)
    city_box.add_child(city_specialization_picker)
    var apply_specialization_button := Button.new()
    apply_specialization_button.text = "ИЗМЕНИТЬ СПЕЦИАЛИЗАЦИЮ"
    apply_specialization_button.pressed.connect(_apply_city_specialization)
    city_box.add_child(apply_specialization_button)
    city_name_input = LineEdit.new()
    city_name_input.placeholder_text = "Новое название города"
    city_box.add_child(city_name_input)
    var rename_city_button := Button.new()
    rename_city_button.text = "ПЕРЕИМЕНОВАТЬ ГОРОД"
    rename_city_button.pressed.connect(_rename_city)
    city_box.add_child(rename_city_button)
    var upgrade_city_button := Button.new()
    upgrade_city_button.text = "УЛУЧШИТЬ ГОРОД (цена указана в описании)"
    upgrade_city_button.pressed.connect(_upgrade_city)
    city_box.add_child(upgrade_city_button)
    var close_city_button := Button.new()
    close_city_button.text = "ЗАКРЫТЬ"
    close_city_button.pressed.connect(_toggle_city_panel)
    city_box.add_child(close_city_button)

    victory_panel = PanelContainer.new()
    victory_panel.anchor_left = 0.5
    victory_panel.anchor_right = 0.5
    victory_panel.anchor_top = 0.5
    victory_panel.anchor_bottom = 0.5
    victory_panel.offset_left = -230
    victory_panel.offset_right = 230
    victory_panel.offset_top = -115
    victory_panel.offset_bottom = 115
    victory_panel.z_index = 30
    victory_panel.visible = false
    root.add_child(victory_panel)
    var victory_box := VBoxContainer.new()
    victory_box.add_theme_constant_override("separation", 12)
    victory_panel.add_child(victory_box)
    var victory_title := Label.new()
    victory_title.text = "КАМПАНИЯ ЗАВЕРШЕНА"
    victory_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    victory_title.add_theme_font_size_override("font_size", 24)
    victory_box.add_child(victory_title)
    var victory_text := Label.new()
    victory_text.text = "Вы достигли целей развития государства. Теперь можно продолжить игру в свободном режиме."
    victory_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    victory_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    victory_box.add_child(victory_text)
    var victory_close := Button.new()
    victory_close.text = "ПРОДОЛЖИТЬ ИГРУ"
    victory_close.pressed.connect(func(): victory_panel.visible = false)
    victory_box.add_child(victory_close)

    profile_panel = PanelContainer.new()
    profile_panel.position = Vector2(350, 185)
    profile_panel.size = Vector2(500, 350)
    profile_panel.visible = false
    root.add_child(profile_panel)
    var profile_box := VBoxContainer.new()
    profile_panel.add_child(profile_box)
    var profile_title := Label.new()
    profile_title.text = "ПРОФИЛЬ ГОСУДАРСТВА"
    profile_title.add_theme_font_size_override("font_size", 22)
    profile_box.add_child(profile_title)
    profile_info_label = Label.new()
    profile_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    profile_info_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
    profile_box.add_child(profile_info_label)
    var close_profile := Button.new()
    close_profile.text = "ЗАКРЫТЬ"
    close_profile.pressed.connect(_toggle_country_profile)
    profile_box.add_child(close_profile)

    var log_panel := PanelContainer.new()
    log_panel.position = Vector2(18, 570)
    log_panel.size = Vector2(560, 128)
    root.add_child(log_panel)
    log_label = RichTextLabel.new()
    log_label.fit_content = true
    log_label.scroll_following = true
    log_panel.add_child(log_label)

    var zoom_box := HBoxContainer.new()
    zoom_box.anchor_left = 0.5
    zoom_box.anchor_right = 0.5
    zoom_box.anchor_top = 1.0
    zoom_box.anchor_bottom = 1.0
    zoom_box.offset_left = -62
    zoom_box.offset_right = 62
    zoom_box.offset_top = -76
    zoom_box.offset_bottom = -24
    root.add_child(zoom_box)
    var zoom_out := Button.new()
    zoom_out.text = "−"
    zoom_out.custom_minimum_size = Vector2(56, 48)
    zoom_out.pressed.connect(_zoom_out)
    zoom_box.add_child(zoom_out)
    var zoom_in := Button.new()
    zoom_in.text = "+"
    zoom_in.custom_minimum_size = Vector2(56, 48)
    zoom_in.pressed.connect(_zoom_in)
    zoom_box.add_child(zoom_in)

    var hint := Label.new()
    hint.text = "Проведите пальцем — вращение | Коснитесь страны — выбор"
    hint.position = Vector2(18, 205)
    root.add_child(hint)
    _create_tutorial_panel(root)


func _create_tutorial_panel(root: Control) -> void:
    tutorial_panel = PanelContainer.new()
    tutorial_panel.anchor_left = 0.5
    tutorial_panel.anchor_right = 0.5
    tutorial_panel.anchor_top = 0.5
    tutorial_panel.anchor_bottom = 0.5
    tutorial_panel.offset_left = -235
    tutorial_panel.offset_right = 235
    tutorial_panel.offset_top = -155
    tutorial_panel.offset_bottom = 155
    tutorial_panel.z_index = 40
    tutorial_panel.visible = false
    root.add_child(tutorial_panel)
    var tutorial_box := VBoxContainer.new()
    tutorial_box.add_theme_constant_override("separation", 14)
    tutorial_panel.add_child(tutorial_box)
    var tutorial_title := Label.new()
    tutorial_title.text = "ПЕРВЫЕ ШАГИ В WORLD DOMINION"
    tutorial_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tutorial_title.add_theme_font_size_override("font_size", 21)
    tutorial_box.add_child(tutorial_title)
    tutorial_text = Label.new()
    tutorial_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    tutorial_text.custom_minimum_size = Vector2(0, 155)
    tutorial_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    tutorial_box.add_child(tutorial_text)
    tutorial_next_button = Button.new()
    tutorial_next_button.custom_minimum_size = Vector2(0, 48)
    tutorial_next_button.pressed.connect(_advance_tutorial)
    tutorial_box.add_child(tutorial_next_button)
    var skip_button := Button.new()
    skip_button.text = "ЗАКРЫТЬ ОБУЧЕНИЕ"
    skip_button.pressed.connect(_finish_tutorial)
    tutorial_box.add_child(skip_button)

func _tutorial_pages() -> Array[String]:
    return [
        "1/6. ВЫБОР СТРАНЫ\nКоснитесь нужной страны на глобусе или выберите её в списке справа. Вращайте Землю одним пальцем, масштаб меняйте кнопками + и − или жестом двумя пальцами.",
        "2/6. ЭКОНОМИКА\nВ верхней панели находятся казна, наука, население, месячный баланс и запасы ресурсов. Следите за балансом: отрицательный результат постепенно снижает стабильность.",
        "3/6. СТРОИТЕЛЬСТВО И РЕСУРСЫ\nСоздавайте города, заводы, электростанции и научные центры. Нефтегазовые комплексы и шахты добывают конечные запасы топлива и руды, фермы производят продовольствие на основе земельного потенциала. Для строительства нужны деньги и материалы.",
        "4/6. ИССЛЕДОВАНИЯ\nНаучные очки открывают технологии. Индустриализация повышает доход, образование увеличивает науку, городское планирование ускоряет рост населения.",
        "5/6. ГОСУДАРСТВО И ДИПЛОМАТИЯ\nНастраивайте налоги и бюджет, запускайте государственные программы, улучшайте отношения с другими странами и заключайте торговые или научные соглашения.",
        "6/6. ХОД И ЦЕЛЬ\nКнопка следующего месяца продвигает время и рассчитывает экономику, ресурсы, рост населения и события. В кампании выполните цели, показанные в верхней панели. В песочнице ограничений по победе нет."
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

func _add_build_button(parent: VBoxContainer, caption: String, kind: String, cost: int) -> void:
    var button := Button.new()
    button.text = "Построить: " + caption
    button.custom_minimum_size = Vector2(0, 42)
    button.pressed.connect(_build.bind(kind, cost))
    parent.add_child(button)

func _add_tech_button(parent: VBoxContainer, caption: String, technology: String, cost: int) -> void:
    var button := Button.new()
    button.text = "Изучить: " + caption
    button.custom_minimum_size = Vector2(0, 38)
    button.pressed.connect(_research_technology.bind(technology, cost))
    parent.add_child(button)

func _toggle_country_profile() -> void:
    profile_panel.visible = not profile_panel.visible
    if profile_panel.visible:
        diplomacy_panel.visible = false
    _refresh_ui()


func _toggle_diplomacy_panel() -> void:
    diplomacy_panel.visible = not diplomacy_panel.visible
    if diplomacy_panel.visible:
        profile_panel.visible = false
        policy_panel.visible = false
        _refresh_diplomacy_ui()
    _refresh_ui()


func _toggle_policy_panel() -> void:
    policy_panel.visible = not policy_panel.visible
    if policy_panel.visible:
        profile_panel.visible = false
        diplomacy_panel.visible = false
        _sync_government_pickers()
    _refresh_policy_ui()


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
        resource_trade_quote_label.text = "Цена за 50 ед. «" + selected_resource + "»: покупка — " + str(prices["buy"]) + ", продажа — " + str(prices["sell"]) + " казны. Мировой индекс: " + str(prices["index"]) + "/100. Учитываются запасы партнёра и общий рынок."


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
        if local_stock > 1950:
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
        if partner_stock > 1950:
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
    _capture_current_country_state()
    selected_country = country_picker.get_item_text(index)
    _activate_country_state(selected_country)
    _log("Вы выбрали страну: " + selected_country)
    _update_country_highlight()
    _refresh_ui()
    _save_game()

func _build(kind: String, cost: int) -> void:
    if treasury < cost:
        _log("Недостаточно средств для строительства: " + kind)
        return
    var material_cost := _building_material_cost(kind)
    if int(resources["Материалы"]) < material_cost:
        _log("Недостаточно материалов для строительства: " + kind + ". Требуется: " + str(material_cost))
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
    var anchor := _country_anchor(selected_country)
    if anchor == Vector2(-999.0, -999.0):
        _log("Не удалось определить место для города в этой стране.")
        return
    var country_city_index := 0
    for site in city_sites:
        if str(site.get("country", "")) == selected_country:
            country_city_index += 1
    var ring_index := float(country_city_index + 1)
    var latitude := clampf(anchor.x + sin(ring_index * 2.4) * minf(1.2, ring_index * 0.22), -82.0, 82.0)
    var longitude := wrapf(anchor.y + cos(ring_index * 2.4) * minf(1.8, ring_index * 0.32), -180.0, 180.0)
    var city_name := "Новый город " + str(country_cities.size() + 1)
    var city := {"country": selected_country, "name": city_name, "population": 20000, "specialization": "Жилой", "level": 1, "latitude": latitude, "longitude": longitude}
    country_cities.append(city)
    city_sites.append(city.duplicate(true))
    _add_city_marker(city, city_sites.size())
    _refresh_city_panel()
    _log("Основан город: " + city_name + ". Население: 20 000.")

func _country_anchor(country_name: String) -> Vector2:
    var file := FileAccess.open("res://data/world_countries.geojson", FileAccess.READ)
    if file == null:
        return Vector2(-999.0, -999.0)
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    if not parsed is Dictionary:
        return Vector2(-999.0, -999.0)
    var wanted := _admin_country_name(country_name)
    var best_polygon: Array = []
    var best_ring: Array = []
    for feature in parsed.get("features", []):
        var properties: Dictionary = feature.get("properties", {})
        if str(properties.get("ADMIN", "")) != wanted:
            continue
        var geometry: Dictionary = feature.get("geometry", {})
        var geometry_type := str(geometry.get("type", ""))
        var coordinates: Variant = geometry.get("coordinates", [])
        var polygons: Array = []
        if geometry_type == "Polygon":
            polygons.append(coordinates)
        elif geometry_type == "MultiPolygon":
            polygons = coordinates
        for polygon in polygons:
            if polygon is Array and not polygon.is_empty():
                var outer: Array = polygon[0]
                if outer.size() > best_ring.size():
                    best_ring = outer
                    best_polygon = polygon
        break
    if best_ring.size() < 4:
        return Vector2(-999.0, -999.0)

    # Unwrap longitudes so countries crossing the date line keep a compact bounding box.
    var first_lon := float(best_ring[0][0])
    var min_lon := 999.0
    var max_lon := -999.0
    var min_lat := 999.0
    var max_lat := -999.0
    var lat_total := 0.0
    var lon_total := 0.0
    for point in best_ring:
        var lon := float(point[0])
        while lon - first_lon > 180.0:
            lon -= 360.0
        while lon - first_lon < -180.0:
            lon += 360.0
        var lat := float(point[1])
        min_lon = minf(min_lon, lon)
        max_lon = maxf(max_lon, lon)
        min_lat = minf(min_lat, lat)
        max_lat = maxf(max_lat, lat)
        lon_total += lon
        lat_total += lat

    var center_lon := lon_total / float(best_ring.size())
    var center_lat := lat_total / float(best_ring.size())
    if _point_in_country_polygon(center_lon, center_lat, best_polygon):
        return Vector2(center_lat, wrapf(center_lon, -180.0, 180.0))

    # A vertex-average can fall outside concave territories; search for an interior point.
    for row in range(1, 40):
        var test_lat := lerpf(min_lat, max_lat, float(row) / 40.0)
        for column in range(1, 40):
            var test_lon := lerpf(min_lon, max_lon, float(column) / 40.0)
            if _point_in_country_polygon(test_lon, test_lat, best_polygon):
                return Vector2(test_lat, wrapf(test_lon, -180.0, 180.0))
    return Vector2(-999.0, -999.0)

func _point_in_country_polygon(longitude: float, latitude: float, polygon: Array) -> bool:
    if polygon.is_empty() or not _point_in_ring(longitude, latitude, polygon[0]):
        return false
    for hole_index in range(1, polygon.size()):
        if _point_in_ring(longitude, latitude, polygon[hole_index]):
            return false
    return true

func _add_city_marker(site: Dictionary, marker_number: int) -> void:
    var marker := Node3D.new()
    marker.name = "CityMarker_" + str(marker_number)
    var lat := float(site.get("latitude", 0.0))
    var lon := float(site.get("longitude", 0.0))
    marker.position = _geo_to_sphere(lon, lat) * 1.012
    var mesh_instance := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.035
    sphere.height = 0.07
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
    label.position = Vector3(0.0, 0.075, 0.0)
    label.font_size = 24
    label.pixel_size = 0.0018
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    label.modulate = Color(1.0, 0.88, 0.62)
    marker.add_child(label)
    globe.add_child(marker)
    city_markers.append(marker)

func _toggle_city_panel() -> void:
    city_panel.visible = not city_panel.visible
    if city_panel.visible:
        profile_panel.visible = false
        diplomacy_panel.visible = false
        policy_panel.visible = false
        _refresh_city_panel()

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
    country_cities[index]["name"] = new_name
    for site_index in range(city_sites.size()):
        var site: Dictionary = city_sites[site_index]
        if str(site.get("country", "")) == selected_country and is_equal_approx(float(site.get("latitude", 0.0)), float(country_cities[index].get("latitude", 0.0))) and is_equal_approx(float(site.get("longitude", 0.0)), float(country_cities[index].get("longitude", 0.0))):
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
    var job_capacity := factories * 18000 + oil_gas_sites * 7000 + mines * 9000 + farms * 5000 + cities * 12000 + labs * 5000
    var workforce := maxi(1, roundi(float(population) * 0.48))
    employment_rate = clampi(62 + int(float(job_capacity) / float(workforce) * 22.0) + (5 if monthly_balance > 0 else -5) - (4 if tax_rate >= 20 else 0), 35, 96)
    if bool(technologies["Образование"]) or bool(government_policies.get("Образование", false)):
        education_level = mini(100, education_level + 1)
    education_level = mini(100, education_level + (1 if labs >= 2 else 0))
    var food_wellbeing := 8 if int(resources["Продовольствие"]) > 250 else (-12 if int(resources["Продовольствие"]) < 50 else 0)
    var energy_wellbeing := 5 if int(resources["Энергия"]) > 200 else (-8 if int(resources["Энергия"]) < 40 else 0)
    living_standard = clampi(35 + int(float(stability) * 0.25) + int(float(employment_rate) * 0.25) + int(float(education_level) * 0.12) + food_wellbeing + energy_wellbeing + (5 if monthly_balance > 100 else 0), 10, 95)
    migration_balance = clampi((living_standard - 50) * 18 + (employment_rate - 70) * 12, -1800, 1800)
    var natural_growth: int = 2500 + cities * 1800 + (1200 if bool(technologies["Городское планирование"]) else 0) + city_population_growth + int(national_profile.get("growth", 0))
    var population_growth: int = maxi(-1000, natural_growth + migration_balance)
    population = maxi(100000, population + population_growth)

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
    var materials_production: int = 20 + factories * 35 + ore_extraction + int(national_profile.get("materials", 0))
    var materials_consumption: int = cities * 8 + power_plants * 12 + labs * 10
    resources["Продовольствие"] = maxi(0, int(resources["Продовольствие"]) + food_production - food_consumption)
    resources["Энергия"] = maxi(0, int(resources["Энергия"]) + energy_production - energy_consumption)
    resources["Материалы"] = maxi(0, int(resources["Материалы"]) + materials_production - materials_consumption + policy_materials)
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
    _log("Налоговая ставка: " + str(tax_rate) + "% | Приоритет бюджета: " + budget_priority + ".")
    _log("Ресурсы: продовольствие " + _signed(food_production - food_consumption) + ", энергия " + _signed(energy_production - energy_consumption) + ", материалы " + _signed(materials_production - materials_consumption) + ".")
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

func _simulate_world_economy() -> void:
    var world_countries := ["Российская Федерация", "США", "Китай", "Индия", "Бразилия", "Германия", "Япония", "Франция"]
    for known_country in world_countries:
        if not country_states.has(known_country):
            country_states[known_country] = _new_country_state(known_country)
    var country_names: Array = country_states.keys()
    var simulated_count := 0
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
        state["treasury"] = maxi(0, int(state.get("treasury", 1200)) + income - upkeep)
        state["science"] = int(state.get("science", 0)) + 3 + labs * 9 + (4 if bool(state.get("technologies", {}).get("Образование", false)) else 0)
        var deposits: Dictionary = state.get("natural_reserves", _country_natural_reserves(country_name)).duplicate(true)
        var fuel_output := mini(int(deposits.get("Топливо", 0)), oil_gas_sites * 40)
        var ore_output := mini(int(deposits.get("Руды", 0)), mines * 30)
        var farm_output := mini(int(deposits.get("Плодородные земли", 0)), farms * 45)
        deposits["Топливо"] = maxi(0, int(deposits.get("Топливо", 0)) - fuel_output)
        deposits["Руды"] = maxi(0, int(deposits.get("Руды", 0)) - ore_output)
        # Arable land remains available; farms do not exhaust the soil reserve.
        state["natural_reserves"] = deposits
        var food := int(state_resources.get("Продовольствие", 500)) + 12 + cities * 10 + farm_output - 10 - int(ceil(float(people) / 12000000.0))
        var energy := int(state_resources.get("Энергия", 500)) + 20 + power_plants * 85 + fuel_output - 8 - cities * 4 - factories * 14 - labs * 8
        var materials := int(state_resources.get("Материалы", 500)) + 15 + factories * 28 + ore_output - cities * 7 - power_plants * 10 - labs * 8
        state_resources["Продовольствие"] = clampi(food, 0, 5000)
        state_resources["Энергия"] = clampi(energy, 0, 5000)
        state_resources["Материалы"] = clampi(materials, 0, 5000)
        state["resources"] = state_resources
        var state_stability := int(state.get("stability", 75))
        var people := int(state.get("population", 1000000))
        var job_capacity := factories * 18000 + oil_gas_sites * 7000 + mines * 9000 + farms * 5000 + cities * 12000 + labs * 5000
        var workforce := maxi(1, roundi(float(people) * 0.48))
        var employment := clampi(62 + int(float(job_capacity) / float(workforce) * 22.0) + (4 if income >= upkeep else -5), 35, 96)
        var education := int(state.get("education_level", 50))
        if bool(state.get("government_policies", {}).get("Образование", false)) or bool(state.get("technologies", {}).get("Образование", false)):
            education = mini(100, education + 1)
        var wellbeing := clampi(35 + int(float(state_stability) * 0.25) + int(float(employment) * 0.25) + int(float(education) * 0.12) + (8 if food > 250 else (-12 if food < 50 else 0)), 10, 95)
        var migration := clampi((wellbeing - 50) * 18 + (employment - 70) * 12, -1800, 1800)
        var growth := maxi(-1000, roundi(float(people) * 0.00012) + cities * 900 + migration)
        state["population"] = maxi(100000, people + growth)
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
        simulated_count += 1
    if simulated_count > 0:
        _log("Мировая симуляция: обновлена экономика " + str(simulated_count) + " других государств.")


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
    return "Цели: города " + str(int(buildings.get("Город", 0))) + "/3 | технологии " + str(_technology_count()) + "/2 | казна " + _format_number(treasury) + "/1 500 | стабильность " + str(stability) + "%/60%"

func _process_monthly_event() -> void:
    if randi_range(1, 100) > 35:
        return
    var event_id := randi_range(0, 4)
    match event_id:
        0:
            resources["Продовольствие"] = int(resources["Продовольствие"]) + 80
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
            treasury = maxi(0, treasury - 70)
            resources["Материалы"] = int(resources["Материалы"]) + 35
            _log("СОБЫТИЕ: обновление инфраструктуры. Расходы 70, материалы +35.")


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
        treasury_label.text = "Казна: " + str(treasury) + "   Наука: " + str(science)
        status_label.text = selected_country + " | " + game_mode + " | " + _month_name(month) + " " + str(year) + " | Стабильность: " + str(stability) + "%"
        population_label.text = "Население: " + _format_number(population)
        economy_label.text = "Баланс за месяц: " + _signed(monthly_balance) + " | Технологии: " + str(_technology_count()) + "/3"
        resource_label.text = "Ресурсы: П " + str(resources["Продовольствие"]) + " | Э " + str(resources["Энергия"]) + " | М " + str(resources["Материалы"])
        objective_label.text = _campaign_objective_text()
    _sync_government_pickers()
    _refresh_policy_ui()
    _refresh_city_panel()
    if is_instance_valid(profile_info_label):
        var cities: int = int(buildings["Город"])
        var factories: int = int(buildings["Завод"])
        var power_plants: int = int(buildings["Электростанция"])
        var labs: int = int(buildings["Научный центр"])
        var industry_index: int = factories * 100 + power_plants * 80 + labs * 60
        var economy_index: int = treasury + factories * 95 + cities * 65 + power_plants * 15
        var national_profile := _country_specialization()
        profile_info_label.text = "Государство: " + selected_country + "\n" + "Национальная специализация: " + str(national_profile.get("name", "Смешанная экономика")) + "\n" + str(national_profile.get("description", "")) + "\n" + "Население: " + _format_number(population) + "\n" + "Занятость: " + str(employment_rate) + "% | Образование: " + str(education_level) + "/100\n" + "Уровень жизни: " + str(living_standard) + "/100 | Миграция/мес.: " + _signed(migration_balance) + "\n" + "Казна: " + _format_number(treasury) + " | Наука: " + str(science) + "\n\n" + "СТРАТЕГИЧЕСКИЕ РЕСУРСЫ\n" + "Продовольствие: " + str(resources["Продовольствие"]) + "\n" + "Энергия: " + str(resources["Энергия"]) + "\n" + "Материалы: " + str(resources["Материалы"]) + "\n\n" + "ИНФРАСТРУКТУРА\n" + "Города: " + str(cities) + " | Заводы: " + str(factories) + "\n" + "Электростанции: " + str(power_plants) + " | Научные центры: " + str(labs) + "\n" + "Добыча: НГК " + str(buildings.get("Нефтегазовый комплекс", 0)) + " | Шахты " + str(buildings.get("Шахта", 0)) + " | Фермы " + str(buildings.get("Ферма", 0)) + "\n" + "Запасы: топливо " + str(natural_reserves.get("Топливо", 0)) + " | руда " + str(natural_reserves.get("Руды", 0)) + " | земли " + str(natural_reserves.get("Плодородные земли", 0)) + "\n" + "Индекс промышленности: " + str(industry_index) + "\n" + "Игровой индекс экономики: " + str(economy_index) + "\n" + "Стабильность: " + str(stability) + "%"

func _signed(value: int) -> String:
    return ("+" if value >= 0 else "") + str(value)

func _technology_count() -> int:
    var count: int = 0
    for value in technologies.values():
        if bool(value):
            count += 1
    return count

func _format_number(value: int) -> String:
    var source := str(value)
    var result := ""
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

func _save_game() -> void:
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
    var result := save.save("user://world_dominion_save.cfg")
    if result == OK:
        _log("Игра сохранена.")
    else:
        _log("Не удалось сохранить игру. Код ошибки: " + str(result))

func _load_game() -> void:
    var save := ConfigFile.new()
    var result := save.load("user://world_dominion_save.cfg")
    if result != OK:
        _log("Сохранение не найдено — начата новая игра.")
        return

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
    else:
        _activate_country_state(selected_country)
    var saved_city_sites: Array = save.get_value("world", "city_sites", [])
    city_sites.clear()
    for site in saved_city_sites:
        if site is Dictionary:
            city_sites.append(site)
    _rebuild_city_markers()
    if country_states.has(selected_country):
        country_cities.clear()
        for city in country_states[selected_country].get("cities", []):
            if city is Dictionary:
                country_cities.append(city.duplicate(true))

    if is_instance_valid(country_picker):
        var country_found := false
        for index in range(country_picker.item_count):
            if country_picker.get_item_text(index) == selected_country:
                country_picker.select(index)
                country_found = true
                break
        if not country_found:
            country_picker.add_item(selected_country)
            country_picker.select(country_picker.item_count - 1)
    _refresh_ui()
    if campaign_won and is_instance_valid(victory_panel):
        victory_panel.visible = true
    _log("Сохранение загружено.")

func _create_main_menu() -> void:
    main_menu_panel = PanelContainer.new()
    main_menu_panel.anchor_left = 0.5
    main_menu_panel.anchor_right = 0.5
    main_menu_panel.anchor_top = 0.5
    main_menu_panel.anchor_bottom = 0.5
    main_menu_panel.offset_left = -250
    main_menu_panel.offset_right = 250
    main_menu_panel.offset_top = -245
    main_menu_panel.offset_bottom = 245
    main_menu_panel.z_index = 20
    interface_root.add_child(main_menu_panel)

    var menu_box := VBoxContainer.new()
    menu_box.add_theme_constant_override("separation", 12)
    main_menu_panel.add_child(menu_box)

    var menu_title := Label.new()
    menu_title.text = "WORLD DOMINION"
    menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    menu_title.add_theme_font_size_override("font_size", 32)
    menu_box.add_child(menu_title)

    var subtitle := Label.new()
    subtitle.text = "СТРАТЕГИЯ. ЗЕМЛЯ. ТВОЁ РЕШЕНИЕ."
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    menu_box.add_child(subtitle)

    var mode_title := Label.new()
    mode_title.text = "ВЫБЕРИТЕ РЕЖИМ"
    mode_title.add_theme_font_size_override("font_size", 18)
    menu_box.add_child(mode_title)

    var campaign_button := Button.new()
    campaign_button.text = "КАМПАНИЯ — современный мир"
    campaign_button.custom_minimum_size = Vector2(0, 52)
    campaign_button.pressed.connect(_start_new_game.bind("Кампания"))
    menu_box.add_child(campaign_button)

    var sandbox_button := Button.new()
    sandbox_button.text = "ПЕСОЧНИЦА — свободная игра"
    sandbox_button.custom_minimum_size = Vector2(0, 52)
    sandbox_button.pressed.connect(_start_new_game.bind("Песочница"))
    menu_box.add_child(sandbox_button)

    var country_title := Label.new()
    country_title.text = "СТРАНА ДЛЯ НОВОЙ ИГРЫ"
    menu_box.add_child(country_title)

    menu_country_picker = OptionButton.new()
    for country in ["Российская Федерация", "США", "Китай", "Индия", "Бразилия", "Германия", "Япония", "Франция"]:
        menu_country_picker.add_item(country)
    menu_country_picker.select(0)
    menu_box.add_child(menu_country_picker)

    continue_button = Button.new()
    continue_button.text = "ПРОДОЛЖИТЬ СОХРАНЕНИЕ"
    continue_button.custom_minimum_size = Vector2(0, 46)
    continue_button.pressed.connect(_continue_game)
    menu_box.add_child(continue_button)

    var save_check := ConfigFile.new()
    continue_button.visible = save_check.load("user://world_dominion_save.cfg") == OK

    var tutorial_menu_button := Button.new()
    tutorial_menu_button.text = "ОБУЧЕНИЕ И ПРАВИЛА"
    tutorial_menu_button.pressed.connect(_show_tutorial)
    menu_box.add_child(tutorial_menu_button)

    var footer := Label.new()
    footer.text = "Прогресс сохраняется автоматически"
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    menu_box.add_child(footer)


func _start_new_game(mode: String) -> void:
    game_mode = mode
    campaign_won = false
    if is_instance_valid(victory_panel):
        victory_panel.visible = false
    selected_country = menu_country_picker.get_item_text(menu_country_picker.selected)
    month = 1
    year = 2026
    country_states.clear()
    city_sites.clear()
    _rebuild_city_markers()
    _activate_country_state(selected_country)
    for index in range(country_picker.item_count):
        if country_picker.get_item_text(index) == selected_country:
            country_picker.select(index)
            break
    _update_country_highlight()
    _refresh_ui()
    main_menu_panel.visible = false
    _log("Начата новая игра: " + game_mode + ". Страна: " + selected_country + ".")
    if not tutorial_completed:
        _show_tutorial()
    _save_game()


func _continue_game() -> void:
    _load_game()
    _update_country_highlight()
    _refresh_ui()
    main_menu_panel.visible = false
    _log("Продолжена сохранённая игра: " + game_mode + ".")


func _show_main_menu() -> void:
    if is_instance_valid(main_menu_panel):
        main_menu_panel.visible = true
        var save_check := ConfigFile.new()
        continue_button.visible = save_check.load("user://world_dominion_save.cfg") == OK


func _log(message: String) -> void:
    if is_instance_valid(log_label):
        log_label.append_text("• " + message + "\n")

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            touch_points[event.index] = event.position
            if touch_points.size() == 1:
                dragging = true
                press_position = event.position
                press_moved = false
            elif touch_points.size() == 2:
                dragging = false
                press_moved = true
                var points: Array = touch_points.values()
                pinch_distance = points[0].distance_to(points[1])
        else:
            if touch_points.size() == 1 and dragging and not press_moved:
                _select_country_at(event.position)
            touch_points.erase(event.index)
            if touch_points.size() < 2:
                pinch_distance = 0.0
            if touch_points.is_empty():
                dragging = false
            elif touch_points.size() == 1:
                var remaining: Vector2 = touch_points.values()[0]
                press_position = remaining
                dragging = true
                press_moved = true
    elif event is InputEventScreenDrag:
        if touch_points.has(event.index):
            touch_points[event.index] = event.position
        if touch_points.size() >= 2:
            var points: Array = touch_points.values()
            var new_distance: float = points[0].distance_to(points[1])
            if pinch_distance > 0.0:
                camera.position.z = clampf(camera.position.z - (new_distance - pinch_distance) * 0.012, 4.0, 12.0)
            pinch_distance = new_distance
        elif dragging:
            if event.position.distance_to(press_position) > 12.0:
                press_moved = true
            globe.rotate_y(-event.relative.x * 0.005)
            globe.rotate_x(-event.relative.y * 0.005)
    elif event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed:
                dragging = true
                press_position = event.position
                press_moved = false
            else:
                if dragging and not press_moved:
                    _select_country_at(event.position)
                dragging = false
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
            _zoom_in()
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            _zoom_out()
    elif event is InputEventMouseMotion and dragging:
        if event.position.distance_to(press_position) > 12.0:
            press_moved = true
        globe.rotate_y(-event.relative.x * 0.005)
        globe.rotate_x(-event.relative.y * 0.005)

func _select_country_at(screen_position: Vector2) -> void:
    var country := _find_country_at(screen_position)
    if country.is_empty():
        return
    var translations := {
        "Russia": "Российская Федерация",
        "United States of America": "США",
        "China": "Китай",
        "India": "Индия",
        "Brazil": "Бразилия",
        "Germany": "Германия",
        "Japan": "Япония",
        "France": "Франция"
    }
    var display_name := str(translations.get(country, country))
    _capture_current_country_state()
    selected_country = display_name
    _activate_country_state(selected_country)
    var found := false
    for index in range(country_picker.item_count):
        if country_picker.get_item_text(index) == display_name:
            country_picker.select(index)
            found = true
            break
    if not found:
        country_picker.add_item(display_name)
        country_picker.select(country_picker.item_count - 1)
    _log("Выбрана страна на глобусе: " + display_name)
    _update_country_highlight()
    _refresh_ui()
    _save_game()

func _admin_country_name(display_name: String) -> String:
    var names := {
        "Российская Федерация": "Russia",
        "США": "United States of America",
        "Китай": "China",
        "Индия": "India",
        "Бразилия": "Brazil",
        "Германия": "Germany",
        "Япония": "Japan",
        "Франция": "France"
    }
    return str(names.get(display_name, display_name))

func _update_country_highlight() -> void:
    if is_instance_valid(country_highlight):
        country_highlight.queue_free()
        country_highlight = null
    var file := FileAccess.open("res://data/world_countries.geojson", FileAccess.READ)
    if file == null:
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    if not parsed is Dictionary:
        return
    var wanted := _admin_country_name(selected_country)
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_LINES)
    var segment_count := 0
    for feature in parsed.get("features", []):
        var properties: Dictionary = feature.get("properties", {})
        if str(properties.get("ADMIN", "")) != wanted:
            continue
        var geometry: Dictionary = feature.get("geometry", {})
        var geometry_type := str(geometry.get("type", ""))
        var coordinates: Variant = geometry.get("coordinates", [])
        var polygons: Array = []
        if geometry_type == "Polygon":
            polygons.append(coordinates)
        elif geometry_type == "MultiPolygon":
            polygons = coordinates
        for polygon in polygons:
            if not polygon is Array:
                continue
            for ring in polygon:
                if not ring is Array or ring.size() < 2:
                    continue
                var previous: Array = ring[0]
                for point_index in range(1, ring.size()):
                    var current: Array = ring[point_index]
                    var lon_a := float(previous[0])
                    var lon_b := float(current[0])
                    if absf(lon_a - lon_b) < 180.0:
                        surface.add_vertex(_geo_to_sphere(lon_a, float(previous[1])) * 1.006)
                        surface.add_vertex(_geo_to_sphere(lon_b, float(current[1])) * 1.006)
                        segment_count += 1
                    previous = current
        break
    if segment_count == 0:
        return
    country_highlight = MeshInstance3D.new()
    country_highlight.name = "SelectedCountryHighlight"
    country_highlight.mesh = surface.commit()
    var highlight_material := StandardMaterial3D.new()
    highlight_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    highlight_material.albedo_color = Color(1.0, 0.68, 0.12, 1.0)
    country_highlight.material_override = highlight_material
    globe.add_child(country_highlight)
    _log("Контур выбранной страны выделен: " + selected_country)

func _find_country_at(screen_position: Vector2) -> String:
    var inverse := globe.global_transform.affine_inverse()
    var ray_origin := inverse * camera.project_ray_origin(screen_position)
    var ray_direction := inverse.basis * camera.project_ray_normal(screen_position)
    var radius := 2.4
    var a := ray_direction.dot(ray_direction)
    var b := 2.0 * ray_origin.dot(ray_direction)
    var c := ray_origin.dot(ray_origin) - radius * radius
    var discriminant := b * b - 4.0 * a * c
    if discriminant < 0.0:
        return ""
    var distance := (-b - sqrt(discriminant)) / (2.0 * a)
    if distance < 0.0:
        distance = (-b + sqrt(discriminant)) / (2.0 * a)
    if distance < 0.0:
        return ""
    var hit := (ray_origin + ray_direction * distance).normalized()
    var longitude := rad_to_deg(atan2(hit.x, hit.z))
    var latitude := rad_to_deg(asin(clampf(hit.y, -1.0, 1.0)))
    var file := FileAccess.open("res://data/world_countries.geojson", FileAccess.READ)
    if file == null:
        return ""
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    if not parsed is Dictionary:
        return ""
    var nearest_country := ""
    var nearest_distance := 999.0
    for feature in parsed.get("features", []):
        var geometry: Dictionary = feature.get("geometry", {})
        var geometry_type := str(geometry.get("type", ""))
        var coordinates: Variant = geometry.get("coordinates", [])
        var polygons: Array = []
        if geometry_type == "Polygon":
            polygons.append(coordinates)
        elif geometry_type == "MultiPolygon":
            polygons = coordinates
        for polygon in polygons:
            if not polygon is Array or polygon.is_empty():
                continue
            var outer_ring: Array = polygon[0]
            if _point_in_ring(longitude, latitude, outer_ring):
                var inside_hole := false
                for hole_index in range(1, polygon.size()):
                    if _point_in_ring(longitude, latitude, polygon[hole_index]):
                        inside_hole = true
                        break
                if not inside_hole:
                    return str(feature.get("properties", {}).get("ADMIN", ""))
            var ring_distance := _distance_to_ring(longitude, latitude, outer_ring)
            if ring_distance < nearest_distance:
                nearest_distance = ring_distance
                nearest_country = str(feature.get("properties", {}).get("ADMIN", ""))
    if nearest_distance <= 0.28:
        return nearest_country
    return ""

func _distance_to_ring(longitude: float, latitude: float, ring: Array) -> float:
    if ring.size() < 2:
        return 999.0
    var nearest := 999.0
    for index in range(1, ring.size()):
        var a: Array = ring[index - 1]
        var b: Array = ring[index]
        var ax := float(a[0])
        var bx := float(b[0])
        while ax - longitude > 180.0:
            ax -= 360.0
        while ax - longitude < -180.0:
            ax += 360.0
        while bx - longitude > 180.0:
            bx -= 360.0
        while bx - longitude < -180.0:
            bx += 360.0
        var ay := float(a[1])
        var by := float(b[1])
        var dx := bx - ax
        var dy := by - ay
        var length_squared := dx * dx + dy * dy
        var t := 0.0
        if length_squared > 0.000001:
            t = clampf(((longitude - ax) * dx + (latitude - ay) * dy) / length_squared, 0.0, 1.0)
        var closest_x := ax + t * dx
        var closest_y := ay + t * dy
        var adjusted_dx := (longitude - closest_x) * cos(deg_to_rad(latitude))
        var adjusted_dy := latitude - closest_y
        nearest = minf(nearest, sqrt(adjusted_dx * adjusted_dx + adjusted_dy * adjusted_dy))
    return nearest

func _point_in_ring(longitude: float, latitude: float, ring: Array) -> bool:
    if ring.size() < 3:
        return false
    var inside := false
    var previous_index := ring.size() - 1
    for current_index in range(ring.size()):
        var current: Array = ring[current_index]
        var previous: Array = ring[previous_index]
        var x1 := float(previous[0])
        var x2 := float(current[0])
        while x1 - longitude > 180.0:
            x1 -= 360.0
        while x1 - longitude < -180.0:
            x1 += 360.0
        while x2 - longitude > 180.0:
            x2 -= 360.0
        while x2 - longitude < -180.0:
            x2 += 360.0
        var y1 := float(previous[1])
        var y2 := float(current[1])
        if (y1 > latitude) != (y2 > latitude):
            var crossing := (x2 - x1) * (latitude - y1) / (y2 - y1) + x1
            if longitude < crossing:
                inside = not inside
        previous_index = current_index
    return inside
