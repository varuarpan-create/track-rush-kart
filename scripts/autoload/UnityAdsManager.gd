class_name UnityAdsManager
extends Node
## UnityAdsManager — wraps the Unity Ads Godot plugin.
## Banner at bottom edge only. No interstitial/app-open/retry/pause/timer ads.

const UNITY_GAME_ID := "800545059"
const TEST_MODE := true
const BANNER_PLACEMENT := "Banner_Android"

signal banner_inset_changed(inset: float)

var banner_inset := 0.0
var banner_position := "bottom"

var unity: Node = null
var _is_initialized := false
var _banner_wanted := false

func _ready() -> void:
	if not Engine.has_singleton("MyClass"):
		push_warning("Unity Ads plugin not found (MyClass).")
		print("UnityAds: plugin not found")
		return
	unity = preload("res://addons/UnityFolder/UnityAds.gd").new()
	unity.game_id = UNITY_GAME_ID
	unity.test_mode = TEST_MODE
	unity.banner_id = BANNER_PLACEMENT
	unity.initialized.connect(_on_initialized)
	unity.banner_loaded.connect(_on_banner_loaded)
	unity.banner_failed.connect(_on_banner_failed)
	add_child(unity)
	print("UnityAds: init started game_id=", UNITY_GAME_ID, " test_mode=", TEST_MODE)

func _on_initialized(success: bool) -> void:
	print("UnityAds: initialized success=", success)
	_is_initialized = success
	if success:
		show_banner()

func _on_banner_loaded(placement_id: String) -> void:
	print("UnityAds: banner loaded placement=", placement_id)
	if not _banner_wanted:
		unity.hideBanner()
		return
	banner_inset = 60.0
	banner_inset_changed.emit(banner_inset)
	unity.showBanner()

func _on_banner_failed(message: String) -> void:
	print("UnityAds: banner failed message=", message)
	push_warning("Unity banner failed: " + message)

func show_banner() -> void:
	_banner_wanted = true
	if unity and _is_initialized:
		print("UnityAds: loading banner placement=", BANNER_PLACEMENT)
		unity.loadBanner(BANNER_PLACEMENT)

func hide_banner() -> void:
	_banner_wanted = false
	if unity:
		unity.hideBanner()
	banner_inset = 0.0
	banner_inset_changed.emit(banner_inset)
