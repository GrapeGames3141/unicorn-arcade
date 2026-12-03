extends Node

const CONTROL_ROOT_SCENES := [
	"res://scenes/main.tscn",
	"res://scenes/startup.tscn",
	"res://scenes/games/cash_counter.tscn",
	"res://scenes/games/coin_count.tscn",
	"res://scenes/games/comet_math_rescue.tscn",
	"res://scenes/games/galaxy_unicorn.tscn",
	"res://scenes/games/mathtris.tscn",
	"res://scenes/games/math_swipe.tscn",
	"res://scenes/games/rhyme_rally.tscn",
	"res://scenes/games/sliding_window.tscn",
	"res://scenes/games/unicorn_jump.tscn",
	"res://scenes/games/word_game.tscn",
	"res://scenes/meta/marketplace.tscn",
	"res://scenes/meta/room_editor.tscn",
	"res://scenes/meta/unicorn_alley.tscn",
]

var failures: Array[String] = []
var checks := 0


func _ready() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func _run() -> void:
	# The runner must stay outside the app wrapper so it can verify a real scene
	# hosted by AppContentViewport without being retired during wrapper changes.
	var tree := get_tree()
	if get_parent() != tree.root:
		reparent(tree.root)
	# SceneTree.scene_changed emits no parameters; call the handler directly so a
	# future signature drift fails this focused runner before device testing.
	AdBarService.call("_on_scene_changed")
	_check(true, "AdBarService accepts the zero-argument scene_changed callback")
	var original_banner_requested: bool = bool(AdBarService.get("_banner_requested"))
	var original_banner_loaded: bool = bool(AdBarService.get("_banner_loaded"))
	var original_banner_request_started_ms: int = int(AdBarService.get("_banner_request_started_ms"))
	AdBarService.set("_banner_requested", true)
	AdBarService.set("_banner_loaded", false)
	AdBarService.set("_ad_view", null)
	AdBarService.set("_banner_request_started_ms", Time.get_ticks_msec())
	_check(not AdBarService.call("_banner_request_is_stale"), "AdBarService keeps a fresh pending native banner request intact")
	AdBarService.set("_banner_request_started_ms", Time.get_ticks_msec() - 8001)
	_check(AdBarService.call("_banner_request_is_stale") and AdBarService.call("_banner_needs_recovery"), "AdBarService marks only a stale or missing pending native banner request recoverable")
	AdBarService.call("_on_window_focus_entered")
	_check(not bool(AdBarService.get("_banner_restore_queued")), "desktop focus restore remains test-safe when native ads are unavailable")
	AdBarService.set("_banner_requested", original_banner_requested)
	AdBarService.set("_banner_loaded", original_banner_loaded)
	AdBarService.set("_banner_request_started_ms", original_banner_request_started_ms)
	var sdk_state := {
		"initialized": AdBarService.get("_sdk_initialized"),
		"initializing": AdBarService.get("_sdk_initializing"),
		"started": AdBarService.get("_sdk_init_started_ms"),
		"last_attempt": AdBarService.get("_sdk_last_attempt_ms"),
		"generation": AdBarService.get("_sdk_init_generation"),
		"shutting_down": AdBarService.get("_shutting_down"),
	}
	AdBarService.set("_shutting_down", false)
	AdBarService.set("_sdk_initialized", false)
	AdBarService.set("_sdk_initializing", true)
	AdBarService.set("_sdk_init_started_ms", 1000)
	AdBarService.set("_sdk_last_attempt_ms", 1000)
	AdBarService.set("_sdk_init_generation", 40)
	_check(not AdBarService.call("_expire_sdk_initialization", 10999) and bool(AdBarService.get("_sdk_initializing")), "AdBarService keeps a pre-timeout SDK initialization live")
	_check(AdBarService.call("_expire_sdk_initialization", 11000) and not bool(AdBarService.get("_sdk_initializing")) and int(AdBarService.get("_sdk_init_generation")) == 41, "AdBarService timeout clears and invalidates the initialization generation")
	_check(not AdBarService.call("_on_mobile_ads_initialized", 40) and not bool(AdBarService.get("_sdk_initialized")), "AdBarService ignores a late callback from an expired generation")
	AdBarService.set("_sdk_initializing", true)
	AdBarService.set("_sdk_init_started_ms", 41000)
	AdBarService.set("_sdk_init_generation", 42)
	_check(not AdBarService.call("_on_mobile_ads_initialized", 41) and bool(AdBarService.get("_sdk_initializing")) and not bool(AdBarService.get("_sdk_initialized")), "AdBarService ignores a stale callback while a newer initialization remains live")
	_check(AdBarService.call("_on_mobile_ads_initialized", 42) and bool(AdBarService.get("_sdk_initialized")) and not bool(AdBarService.get("_sdk_initializing")), "AdBarService accepts only the current initialization generation")
	AdBarService.set("_sdk_initialized", false)
	AdBarService.set("_sdk_last_attempt_ms", 5000)
	_check(not AdBarService.call("_can_begin_sdk_initialization", 34999) and AdBarService.call("_can_begin_sdk_initialization", 35000), "AdBarService enforces the thirty-second initialization retry boundary")
	AdBarService.set("_sdk_last_attempt_ms", -1)
	_check(AdBarService.call("_can_begin_sdk_initialization", 1), "AdBarService first initialization attempt is not blocked by early process uptime")
	if not Engine.has_singleton("PoingGodotAdMob"):
		AdBarService.set("_sdk_initializing", false)
		AdBarService.call("_initialize_mobile_ads", 72000)
		_check(not bool(AdBarService.get("_sdk_initializing")) and int(AdBarService.get("_sdk_last_attempt_ms")) == 72000, "AdBarService missing native singleton exits cleanly and rate-limits the attempt")
	AdBarService.set("_sdk_initialized", sdk_state["initialized"])
	AdBarService.set("_sdk_initializing", sdk_state["initializing"])
	AdBarService.set("_sdk_init_started_ms", sdk_state["started"])
	AdBarService.set("_sdk_last_attempt_ms", sdk_state["last_attempt"])
	AdBarService.set("_sdk_init_generation", sdk_state["generation"])
	AdBarService.set("_shutting_down", sdk_state["shutting_down"])
	await get_tree().process_frame
	await get_tree().process_frame
	var app_layout := get_tree().root.find_child("AppViewportLayout", true, false) as VBoxContainer
	var render_area := get_tree().root.find_child("GameRenderArea", true, false) as SubViewportContainer
	var content_viewport := get_tree().root.find_child("AppContentViewport", true, false) as SubViewport
	var ad_bar_area := get_tree().root.find_child("AdBarArea", true, false) as Control
	_check(is_instance_valid(app_layout) and is_instance_valid(render_area) and is_instance_valid(content_viewport) and is_instance_valid(ad_bar_area), "AdBarService owns a persistent content viewport and a separate ad-slot sibling")
	_check(AdBarService.call("_can_manage_app_layout") and AdBarService.call("_app_layout_is_live") and app_layout.get_parent() == tree.root and render_area.get_parent() == app_layout and content_viewport.get_parent() == render_area and ad_bar_area.get_parent() == app_layout, "AdBarService reuses its wrapper only while its service and every layout child remain live in the expected root ancestry")
	if OS.is_debug_build() and not FileAccess.file_exists("res://config/admob.json"):
		_check(AdBarService.ads_enabled() and AdBarService.call("_banner_unit_id") == "ca-app-pub-3940256099942544/6300978111" and not AdBarService.should_show_for_player_logged_in(""), "debug builds without the gitignored AdMob config use the official test banner while keeping login ad-free")
	for path in CONTROL_ROOT_SCENES:
		var packed := load(path) as PackedScene
		var root := packed.instantiate()
		_check(root is Control, "%s has a Control scene root" % path)
		if root is Control:
			var control := root as Control
			_check(is_equal_approx(control.anchor_left, 0.0) and is_equal_approx(control.anchor_top, 0.0) and is_equal_approx(control.anchor_right, 1.0) and is_equal_approx(control.anchor_bottom, 1.0), "%s remains full-rect inside the app content viewport" % path)
		root.free()
	var original_data := AppState.data.duplicate(true)
	AppState.data = SaveService.default_profile("Ad Layout Hero")
	AppState.data["owned_companions"] = ["sparkle", "rainbow", "star", "cloud", "dream", "mystic"]
	AppState.data["player"]["equipped_companion"] = "mystic"
	AppState.shell_view = "home"
	var home := preload("res://scenes/main.tscn").instantiate()
	tree.root.add_child(home)
	tree.current_scene = home
	AdBarService.call("_host_current_scene")
	await home.page_build_complete
	for _frame in 3:
		await get_tree().process_frame
	AdBarService.call("_set_reservation_active", true)
	home.call("_show_dashboard")
	await home.page_build_complete
	AdBarService.call("_set_reservation_active", true)
	for _frame in 3:
		await get_tree().process_frame
	var window_size := tree.root.get_visible_rect().size
	var slot_height := ad_bar_area.size.y if is_instance_valid(ad_bar_area) else 0.0
	var gutter_height := ad_bar_area.position.y - render_area.position.y - render_area.size.y
	var content_scene := AdBarService.content_scene()
	_check(slot_height > 0.0 and is_equal_approx(app_layout.size.y, window_size.y) and is_equal_approx(render_area.size.y, window_size.y - slot_height - 24.0) and content_viewport.get_visible_rect().size.is_equal_approx(render_area.size), "active banner keeps the app layout root-sized while the render viewport is exactly the window minus its separate slot and 24-pixel gutter")
	_check(is_equal_approx(gutter_height, 24.0) and is_equal_approx(float(app_layout.get_theme_constant("separation")), gutter_height) and is_equal_approx(content_viewport.get_visible_rect().size.y, render_area.size.y), "the active 24-pixel gutter is a VBox gap outside AppContentViewport, between game content and the native banner slot")
	_check(ad_bar_area.get_parent() == app_layout and is_equal_approx(ad_bar_area.size.x, app_layout.size.x) and is_equal_approx(render_area.size.x, app_layout.size.x), "the native ad slot remains a full-width sibling of the game render area")
	_check(ad_bar_area.get_global_rect().end.is_equal_approx(window_size), "dashboard ad slot ends at the bottom-right corner of the window")
	_check(is_equal_approx(slot_height, float(AdBarService.config().get("banner_height_dp", 60.0))), "the pending ad slot uses the configured fallback height until the native view can be measured")
	_check(tree.current_scene == null and content_scene == home and content_scene.get_parent() == content_viewport and content_scene.get_viewport() == content_viewport, "the ad service owns the actual Main route while the hosted SceneTree current scene is intentionally clear")
	_check(home.find_children("CategoryIcon", "ArcadePictogram", true, false).size() == 4 and home.is_visible_in_tree() and get_tree().root.find_child("AdDisclosure", true, false) == null, "dashboard remains visibly built inside the reduced content viewport without a duplicate Godot disclosure")
	AdBarService.call("_set_reservation_active", false)
	for _frame in 2:
		await get_tree().process_frame
	gutter_height = ad_bar_area.position.y - render_area.position.y - render_area.size.y
	_check(is_zero_approx(ad_bar_area.size.y) and is_zero_approx(gutter_height) and is_zero_approx(float(app_layout.get_theme_constant("separation"))) and is_equal_approx(app_layout.size.y, window_size.y) and is_equal_approx(render_area.size.y, window_size.y) and content_viewport.get_visible_rect().size.is_equal_approx(window_size), "disabling ads collapses both the ad slot and gutter, restoring full-height content without shrinking the app layout")
	home.call("_show_home")
	await home.page_build_complete
	AdBarService.call("_set_reservation_active", true)
	for _frame in 2:
		await get_tree().process_frame
	var meadow := home.find_child("MeadowCompanionStage3D", true, false)
	var display := home.find_child("MeadowCompanionDisplay", true, false)
	var roots := []
	var models := []
	if is_instance_valid(meadow):
		roots = meadow.find_children("MeadowTravelRoot_*", "Node3D", true, false)
		models = meadow.find_children("LiveUnicornModel_*", "Node3D", true, false)
	var hero_root: Node3D = null
	var background_scale := 0.0
	var mid_count := 0
	var rear_count := 0
	var background_z: Array[float] = []
	for root in roots:
		if bool(root.get_meta("hero", false)):
			hero_root = root
		elif root.get_child_count() > 0:
			background_scale = maxf(background_scale, (root.get_child(0) as Node3D).scale.x)
			background_z.append(root.position.z)
			if str(root.get_meta("formation_row", "")) == "mid":
				mid_count += 1
			elif str(root.get_meta("formation_row", "")) == "rear":
				rear_count += 1
	background_z.sort()
	var laterally_spread := true
	for index in range(1, background_z.size()):
		laterally_spread = laterally_spread and background_z[index] - background_z[index - 1] >= 2.4
	_check(is_instance_valid(meadow) and is_instance_valid(display) and roots.size() == 6 and models.size() == 6 and is_instance_valid(hero_root) and is_equal_approx(hero_root.position.x, -5.8) and is_equal_approx(hero_root.position.y, -2.6) and hero_root.get_child(0).scale.x > background_scale and mid_count == 2 and rear_count == 3 and laterally_spread, "home shared meadow keeps the equipped hero lower and camera-near, with a staggered two-mid/three-rear companion formation")
	var layout_id: int = app_layout.get_instance_id()
	var render_area_id: int = render_area.get_instance_id()
	var content_viewport_id: int = content_viewport.get_instance_id()
	var ad_bar_area_id: int = ad_bar_area.get_instance_id()
	var old_content_id: int = home.get_instance_id()
	var change_error: Error = tree.change_scene_to_file("res://scenes/games/cash_counter.tscn")
	_check(change_error == OK, "SceneTree accepts a transition away from content hosted by AppContentViewport")
	for _frame in 4:
		await get_tree().process_frame
	var transitioned_content: Node = AdBarService.content_scene()
	_check(is_instance_valid(app_layout) and is_instance_valid(render_area) and is_instance_valid(content_viewport) and is_instance_valid(ad_bar_area) and app_layout.get_instance_id() == layout_id and render_area.get_instance_id() == render_area_id and content_viewport.get_instance_id() == content_viewport_id and ad_bar_area.get_instance_id() == ad_bar_area_id, "a SceneTree transition preserves the same persistent app layout, render area, content viewport, and ad slot")
	_check(is_instance_valid(transitioned_content) and not is_instance_valid(home) and old_content_id != transitioned_content.get_instance_id() and tree.current_scene == null and transitioned_content.get_parent() == content_viewport and AdBarService.content_scene() == transitioned_content and AdBarService.call("_app_layout_is_live"), "a SceneTree transition retires only the old route then leaves the ad service owning the new hosted route in the still-live content viewport")
	if OS.has_feature("editor") and not AdBarService._platform_supports_ads():
		await _test_banner_placement(ad_bar_area, render_area)
	AppState.data = original_data
	if failures.is_empty():
		print("AD_LAYOUT_INTEGRATION_OK: %d checks" % checks)
		get_tree().quit(0)
	else:
		for failure in failures:
			push_error(failure)
		get_tree().quit(1)


func _test_banner_placement(slot: Control, game: Control) -> void:
	var window := get_tree().root
	var original_size := window.size
	var original_config := AdBarService.config()
	var plugin_name := &"PoingGodotAdMobAdView"
	var mock := AdView._plugin
	Engine.register_singleton(plugin_name, mock)
	AdBarService._config = {"android_banner_unit_id": AdBarService.GOOGLE_TEST_BANNER_UNIT_ID}
	AdBarService._show_banner()
	var view := AdBarService._ad_view
	_check(view != null, "the service creates a test banner through the AdMob wrapper")
	if view != null:
		var banner: Control = mock._ads[view._uid]["ui"]
		window.size = Vector2i(360, 800)
		await get_tree().process_frame
		await get_tree().process_frame
		_check(slot.size.y > 0 and slot.get_global_rect().end.is_equal_approx(window.get_visible_rect().end), "space is reserved at the bottom while the banner loads")
		await get_tree().create_timer(0.7).timeout
		_check(AdBarService._banner_loaded and banner.is_visible_in_tree(), "the delayed mock banner becomes visible")
		for size_px: Vector2i in [Vector2i(360, 800), Vector2i(720, 1600), Vector2i(800, 1280), Vector2i(1280, 720), Vector2i(393, 873)]:
			window.size = size_px
			await get_tree().process_frame
			await get_tree().process_frame
			var to_pixels := window.get_stretch_transform()
			var banner_px := to_pixels * banner.get_global_rect()
			var slot_px := to_pixels * slot.get_global_rect()
			var game_px := to_pixels * game.get_global_rect()
			_check(banner.is_visible_in_tree() and absf(banner_px.end.y - size_px.y) <= 1.0, "visible banner bottom matches the screen at %s" % size_px)
			_check(absf(slot_px.end.y - size_px.y) <= 1.0 and absf(slot_px.position.y - banner_px.position.y) <= 1.0, "reserved slot matches the banner on screen at %s" % size_px)
			_check(game_px.end.y < banner_px.position.y, "the game stays above the banner at %s" % size_px)
		# Android can report the new density while the previous creative is still visible.
		mock.on_ad_loaded.emit(view._uid)
		await get_tree().process_frame
		var visible_height := banner.size.y
		mock._ads[view._uid]["height"] = 25
		AdBarService._on_viewport_size_changed()
		await get_tree().process_frame
		await get_tree().process_frame
		_check(slot.size.y >= visible_height - 1.0, "a smaller SDK measurement preserves space for the displayed creative")
		mock.on_ad_loaded.emit(view._uid)
		await get_tree().process_frame
		await get_tree().process_frame
		_check(banner.size.y < visible_height and absf(slot.size.y - banner.size.y) <= 1.0, "the slot shrinks when the smaller creative actually loads")
		AdBarService._resize_banner_if_needed()
		_check(AdBarService._ad_view == view, "matching adaptive dimensions keep the existing banner")
		# Model a previously requested size that no longer fits the current window.
		view.ad_size.height = 25
		AdBarService._on_viewport_size_changed()
		await AdBarService._banner_resize_timer.timeout
		var replacement := AdBarService._ad_view
		_check(replacement != null and replacement != view, "resizing requests a fresh adaptive creative")
		view.ad_listener.on_ad_loaded.call()
		view.ad_listener.on_ad_failed_to_load.call(LoadAdError.new(null, 3, "test", "No fill", null))
		_check(AdBarService._ad_view == replacement and not AdBarService._banner_loaded, "late callbacks from the old view leave the new request intact")
		await get_tree().create_timer(0.7).timeout
		_check(AdBarService._banner_loaded, "the replacement test banner loads")
	AdBarService.sync_for_player("")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(AdBarService._ad_view == null and is_zero_approx(slot.size.y) and game.get_global_rect().end.is_equal_approx(window.get_visible_rect().end), "logout removes the banner and restores the full game area")
	Engine.unregister_singleton(plugin_name)
	AdBarService._config = original_config
	window.size = original_size
