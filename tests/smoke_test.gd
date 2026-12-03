extends SceneTree
# Regression test for the whole game, driven by real touch events:
#   godot --headless --path . -s tests/smoke_test.gd
# Needs data/world_countries.geojson. Exits with code 1 if any check fails.

const SCENE := "res://Main.tscn"
const SAVE := "user://smoke_test.cfg"
const TESTS := [
    "_test_menu_is_modal",
    "_test_every_country_can_be_picked",
    "_test_globe_gestures",
    "_test_panels",
    "_test_action_list_scrolls",
    "_test_cities_stay_inside_countries",
    "_test_economy",
    "_test_save_and_load"
]

var game: Node
var failures := 0
var finished := false

func _initialize() -> void:
    create_timer(120.0).timeout.connect(_abort)
    Input.emulate_touch_from_mouse = true # ScrollContainer scrolls by finger only on a touch screen.
    await process_frame # The headless window resets its size on the first frame.
    await _resize(Vector2i(1280, 720))
    _run()

func _abort() -> void:
    print("FAIL the test has not finished in time")
    quit(1)

func _finalize() -> void:
    if not finished:
        print("FAIL the game has closed before the end of the test")
        quit(1)

func _run() -> void:
    _delete_save()
    await _start_app()
    for test in TESTS:
        # A script error cuts a function short without stopping the program, so every test returns true at its end.
        if await call(test) != true:
            _check(false, test + " has not reached its end")
    var engine_log := FileAccess.get_file_as_string("user://logs/godot.log")
    var errors := Array(engine_log.split("\n")).filter(func(line: String): return line.contains("ERROR:"))
    _check(not engine_log.is_empty() and errors.is_empty(), "the engine has reported no errors: " + str(errors))
    _delete_save()
    finished = true
    print("Failed checks: " + str(failures))
    quit(1 if failures > 0 else 0)

func _test_menu_is_modal() -> bool:
    _check(game.main_menu_panel.visible and not game.continue_button.visible, "first launch shows the menu without a saved game")
    var menu: Rect2 = game.main_menu_panel.get_global_rect()
    var place := Vector2(menu.get_center().x, menu.position.y + 30.0) # The title: no button there, the globe behind it.
    await _put_land_under(place)
    await _tap(place)
    _check(game.selected_country == "Российская Федерация" and not FileAccess.file_exists(SAVE), "touches do not reach the globe through the menu")
    game._show_tutorial()
    game._finish_tutorial()
    _check(not FileAccess.file_exists(SAVE), "reading the tutorial does not create a saved game")
    game._request_new_game("Песочница")
    await _globe_stop()
    return true

func _test_every_country_can_be_picked() -> bool:
    var wrong: Array[String] = []
    for country in game.country_shapes:
        if game._country_at(game.country_shapes[country]["center"], 0.0) != country:
            wrong.append(country)
    _check(game.country_shapes.size() > 200 and wrong.is_empty(), "every country is found by its central point, wrong: " + str(wrong))
    return true

func _test_globe_gestures() -> bool:
    for country in ["Индия", "Canada", "Argentina", "Iceland"]:
        _face(country)
        await _frames(2)
        await _tap(_screen_point(game.country_shapes[country]["center"]))
        _check(game.selected_country == country, "a tap on the globe selects " + country + ", got " + game.selected_country)
    for country in ["Chad", "Российская Федерация"]:
        _face(country)
        await _frames(2)
        var before := _screen_point(game.country_shapes[country]["center"])
        await _swipe(Vector2(640, 360), Vector2(720, 400))
        var shift := _screen_point(game.country_shapes[country]["center"]) - before
        # Far from the equator a point moves along an arc, hence the tolerance.
        _check(shift.distance_to(Vector2(80, 40)) < 24.0, "the globe follows the finger over " + country + ", shift " + str(shift.round()))
    _check(game.selected_country == "Iceland", "a swipe does not select a country")
    var distance: float = game.camera.position.z
    _touch(Vector2(600, 360), true, 0)
    _touch(Vector2(700, 360), true, 1)
    _move(Vector2(560, 360), Vector2(-40, 0), 0)
    _move(Vector2(740, 360), Vector2(40, 0), 1)
    _touch(Vector2(560, 360), false, 0)
    _touch(Vector2(740, 360), false, 1)
    await _frames(2)
    _check(game.camera.position.z < distance and game.selected_country == "Iceland", "spreading two fingers zooms in")
    game.country_picker.select(0)
    game._on_country_selected(0)
    await _globe_stop()
    var center := _screen_point(game.country_shapes["Российская Федерация"]["center"])
    _check(center.distance_to(Vector2(640, 360)) < 8.0, "choosing a country in the list turns the globe to it, its center is at " + str(center.round()))
    return true

func _test_panels() -> bool:
    game._build("Город", 300)
    var actions: Control = game.country_picker.get_parent().get_parent()
    for screen in [[Vector2i(1280, 720), 0], [Vector2i(2400, 1080), 0], [Vector2i(2400, 1080), 63], [Vector2i(1920, 1200), 0], [Vector2i(2048, 1536), 0]]:
        await _resize(screen[0])
        game.interface_root.offset_left = screen[1] # The width of a camera cutout.
        var problems: Array[String] = []
        for panel in game._center_panels() + [actions, game.main_menu_panel, game.tutorial_panel, game.victory_panel]:
            var was_visible: bool = panel.visible
            panel.visible = true
            await _frames(3)
            problems.append_array(await _unreachable_controls(panel))
            if panel in game._center_panels() and panel.get_global_rect().intersects(actions.get_global_rect()):
                problems.append("a panel covers the list of actions")
            panel.visible = was_visible
        _check(problems.is_empty(), "every button is reachable at " + str(screen) + ", problems: " + str(problems))
    game.interface_root.offset_left = 0
    await _resize(Vector2i(1280, 720))

    game._toggle_country_profile()
    game._toggle_city_panel()
    _check(game.city_panel.visible and not game.profile_panel.visible, "only one panel is open at a time")
    await _frames(3)
    game.city_specialization_picker.select(2)
    var button := _find_button(game.city_panel, "ИЗМЕНИТЬ СПЕЦИАЛИЗАЦИЮ")
    _scroll_of(button).ensure_control_visible(button)
    await _frames(3)
    var place := button.get_global_rect().get_center()
    await _put_land_under(place)
    await _tap(place)
    _check(game.selected_country == "Российская Федерация" and game.country_cities[0]["specialization"] == "Научный", "a button above the globe works and does not switch the country")
    game._toggle_diplomacy_panel()
    game.country_picker.select(5)
    game._on_country_selected(5)
    game.resources["Энергия"] = 777
    game._refresh_ui()
    _check(game.diplomacy_status_label.text.contains("Э 777"), "the open diplomacy panel follows the current country")
    game._close_center_panels()
    await _globe_stop()

    for index in range(60):
        game._log("Строка " + str(index))
    await _frames(4)
    var log_scroll := _scroll_of(game.log_label)
    var log_bar := log_scroll.get_v_scroll_bar()
    _check(log_scroll.scroll_vertical + log_bar.page >= log_bar.max_value - 1.0 and root.get_visible_rect().encloses(log_scroll.get_global_rect()), "the latest message is visible in the log")
    return true

func _test_action_list_scrolls() -> bool:
    var button := _find_button(game.country_picker.get_parent(), "Завод")
    var scroll := _scroll_of(button)
    scroll.scroll_vertical = 0
    await _frames(3)
    var factories: int = game.buildings["Завод"]
    var basis: Basis = game.globe.basis
    var start := button.get_global_rect().get_center()
    _check(scroll.scroll_vertical == 0 and scroll.get_global_rect().has_point(start), "the list is at its beginning before the swipe")
    await _swipe(start, start - Vector2(0, 150))
    _check(scroll.scroll_vertical > 80 and game.buildings["Завод"] == factories and game.globe.basis.is_equal_approx(basis), "a swipe over a button scrolls the list, builds nothing and leaves the globe alone")
    await _frames(60)
    var month: int = game.month
    await _tap(_find_button(game.country_picker.get_parent(), "ЗАВЕРШИТЬ МЕСЯЦ").get_global_rect().get_center())
    _check(game.month == month + 1, "the end-of-month button is always on screen")
    return true

func _test_cities_stay_inside_countries() -> bool:
    var outside := 0
    for country in game.country_shapes:
        game.city_sites.clear()
        for index in range(6):
            var place: Vector2 = game._new_city_place(country)
            game.city_sites.append({"country": country, "longitude": place.x, "latitude": place.y})
            if not game._point_in_polygons(place, game.country_shapes[country]["polygons"]):
                outside += 1
    game.city_sites.clear()
    _check(outside == 0, "new cities stay inside their countries, outside: " + str(outside))
    return true

func _test_economy() -> bool:
    seed(1)
    game._start_new_game("Песочница")
    for index in range(60):
        game._next_month()
    var starving: Array[String] = []
    for country in game.MAIN_COUNTRIES:
        if country != game.selected_country and (int(game.country_states[country]["resources"]["Продовольствие"]) < 500 or int(game.country_states[country]["stability"]) < 70):
            starving.append(country)
    _check(starving.is_empty(), "other countries do not starve in five years: " + str(starving))
    game.treasury = -500
    for index in range(200):
        game._process_monthly_event()
        if game.treasury >= 0:
            break
        game.treasury = -500
    _check(game.treasury < 0 and game._treasury_after(-500, -70) == -500 and game._treasury_after(50, -70) == 0, "expenses do not write off a debt")
    _check(game._format_number(-500) == "-500" and game._format_number(146000000) == "146 000 000", "numbers are grouped by thousands")
    game._start_new_game("Песочница")
    game._next_month()
    var employment: int = game.employment_rate
    game.buildings["Завод"] = 10
    game._next_month()
    _check(game.employment_rate > employment, "factories raise employment in a large country")
    game.selected_country = "Нет на карте"
    game.treasury = 1000
    game._build("Город", 300)
    _check(game.treasury == 1000, "a city that has no place on the map costs nothing")
    return true

func _test_save_and_load() -> bool:
    game._start_new_game("Кампания")
    game._build("Город", 300)
    game.city_picker.select(0)
    game.city_name_input.text = "Северный [b]"
    game._rename_city()
    game._next_month()
    game.campaign_won = true
    game._save_game()
    var expected := [game.selected_country, game.month, game.year, game.treasury, game.resources.duplicate(), game.city_sites.duplicate(true), game.country_cities.duplicate(true), game.country_states.duplicate(true)]
    game.queue_free()
    await _frames(2)
    await _start_app()
    var actual := [game.selected_country, game.month, game.year, game.treasury, game.resources, game.city_sites, game.country_cities, game.country_states]
    _check(_fingerprint(actual) == _fingerprint(expected), "a saved game is restored after a restart")
    _check(game.main_menu_panel.visible and game.continue_button.visible and not game.victory_panel.visible, "a won campaign does not cover the menu at launch")
    game._request_new_game("Песочница")
    _check(game.new_game_dialog.visible and game.game_mode == "Кампания", "starting over asks for confirmation")
    game._go_back()
    _check(not game.new_game_dialog.visible and game.main_menu_panel.visible, "the back button cancels the confirmation")
    game.menu_country_picker.show_popup()
    await _frames(2)
    game._go_back()
    _check(not game.menu_country_picker.get_popup().visible and game.main_menu_panel.visible, "the back button closes an open list")
    game._continue_game()
    game._toggle_city_panel()
    game._go_back()
    _check(not game.city_panel.visible and not game.main_menu_panel.visible, "the back button closes the open panel")
    game._go_back()
    _check(game.main_menu_panel.visible, "the next press of the back button opens the menu")
    return true

# The save file sorts dictionary keys and keeps six digits of a fraction, so compare without regard to that.
func _fingerprint(value: Variant) -> String:
    match typeof(value):
        TYPE_DICTIONARY:
            var keys: Array = value.keys()
            keys.sort()
            return "{" + ", ".join(keys.map(func(key): return str(key) + ": " + _fingerprint(value[key]))) + "}"
        TYPE_ARRAY:
            return "[" + ", ".join(value.map(_fingerprint)) + "]"
        TYPE_FLOAT:
            return "%.2f" % value
    return str(value)

func _start_app() -> void:
    game = load(SCENE).instantiate()
    game.save_path = SAVE
    root.add_child(game)
    await _globe_stop()

func _delete_save() -> void:
    if FileAccess.file_exists(SAVE):
        DirAccess.remove_absolute(SAVE)

func _check(passed: bool, what: String) -> void:
    print(("ok   " if passed else "FAIL ") + what)
    if not passed:
        failures += 1

# The globe turns to the current country for a fraction of a second.
func _globe_stop() -> void:
    while game.globe_tween and game.globe_tween.is_running():
        await process_frame
    await _frames(3)

func _resize(size: Vector2i) -> void:
    root.size = size
    await _frames(4)
    var canvas := root.get_visible_rect().size
    _check(root.size == size and absf(canvas.aspect() - Vector2(size).aspect()) < 0.01, "the window is " + str(size) + ", the canvas is " + str(canvas))

func _frames(count: int) -> void:
    for index in range(count):
        await process_frame

func _send(event: InputEvent) -> void:
    Input.parse_input_event(event)
    Input.flush_buffered_events()

func _touch(place: Vector2, pressed: bool, index: int = 0) -> void:
    var event := InputEventScreenTouch.new()
    event.index = index
    event.pressed = pressed
    event.position = root.get_final_transform() * place
    _send(event)

func _move(place: Vector2, relative: Vector2, index: int = 0) -> void:
    var event := InputEventScreenDrag.new()
    event.index = index
    event.position = root.get_final_transform() * place
    event.relative = root.get_final_transform().basis_xform(relative)
    _send(event)

func _tap(place: Vector2) -> void:
    _touch(place, true)
    await _frames(3)
    _touch(place, false)
    await _frames(3)

func _swipe(from: Vector2, to: Vector2) -> void:
    _touch(from, true)
    await _frames(2)
    for step in range(10):
        _move(from.lerp(to, (step + 1) / 10.0), (to - from) / 10.0)
        await _frames(1)
    _touch(to, false)
    await _frames(3)

func _face(country: String) -> void:
    var center: Vector2 = game.country_shapes[country]["center"]
    game._turn_globe(-deg_to_rad(center.x), deg_to_rad(center.y))

func _screen_point(place: Vector2) -> Vector2:
    return game.camera.unproject_position(game.globe.global_transform * game._geo_to_sphere(place.x, place.y))

# Turns the globe until there is a foreign country under the given point of the screen.
func _put_land_under(place: Vector2) -> void:
    if game.globe_tween:
        game.globe_tween.kill()
    for yaw in range(-180, 180, 10):
        game._turn_globe(deg_to_rad(yaw), 0.2)
        await _frames(1)
        if not game._find_country_at(place) in ["", "Российская Федерация"]:
            return
    _check(false, "the test could not put land under " + str(place))

func _find_button(node: Node, text: String) -> Button:
    if node is Button and node.text.begins_with(text):
        return node
    for child in node.get_children():
        var found := _find_button(child, text)
        if found:
            return found
    return null

func _scroll_of(node: Node) -> ScrollContainer:
    while node and not node is ScrollContainer:
        node = node.get_parent()
    return node as ScrollContainer

func _unreachable_controls(panel: Control) -> Array[String]:
    var result: Array[String] = []
    var screen := root.get_visible_rect()
    for control in panel.find_children("*", "Control", true, false):
        if not (control is BaseButton or control is LineEdit) or not control.is_visible_in_tree():
            continue
        var scroll := _scroll_of(control)
        if scroll:
            scroll.ensure_control_visible(control)
            await _frames(1)
        var visible_area := screen.intersection(scroll.get_global_rect()) if scroll else screen
        if not visible_area.grow(1.0).encloses(control.get_global_rect()):
            result.append(control.text)
    return result
