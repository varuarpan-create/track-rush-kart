class_name UnityAdsManager
extends Node
## UnityAdsManager — wraps the Unity Ads Godot plugin.
## Banner at bottom edge, app-open ad once per session. No mid-game/retry/pause/timer ads.

const UNITY_GAME_ID := "1234567"   # replace with your Unity Ads Game ID
const TEST_MODE := true
const INTERSTITIAL_PLACEMENT := "video"
const BANNER_PLACEMENT := "banner"

signal banner_inset_changed(inset: float)

var banner_inset := 0.0
var banner_position := "bottom"

var unity: Node = null
var hasShownOpenAdThisSession := false
var _interstitial_ready := false

func _ready() -> void:
	if not Engine.has_singleton("MyClass"):
		push_warning("Unity Ads plugin not found (MyClass).")
		return
	unity = preload("res://addons/UnityFolder/UnityAds.gd").new()
	add_child(unity)
	unity.game_id = UNITY_GAME_ID
	unity.test_mode = TEST_MODE
	unity.interstitial_id = INTERSTITIAL_PLACEMENT
	unity.banner_id = BANNER_PLACEMENT
	unity.initialized.connect(_on_initialized)
	unity.ad_loaded.connect(_on_ad_loaded)
	unity.ad_failed.connect(_on_ad_failed)
	unity.banner_loaded.connect(_on_banner_loaded)
	unity.banner_failed.connect(_on_banner_failed)
	unity.initialize(UNITY_GAME_ID, TEST_MODE)

func _on_initialized(success: bool) -> void:
	if not success:
		return
	# App-open ad once per session.
	if not hasShownOpenAdThisSession:
		hasShownOpenAdThisSession = true
		unity.loadAd(INTERSTITIAL_PLACEMENT)

func _on_ad_loaded(placement_id: String) -> void:
	if placement_id == INTERSTITIAL_PLACEMENT and not _interstitial_ready:
		_interstitial_ready = true
		unity.showAd(placement_id)

func _on_ad_failed(message: String) -> void:
	push_warning("Unity ad failed: " + message)

func _on_banner_loaded(placement_id: String) -> void:
	banner_inset = 60.0
	banner_inset_changed.emit(banner_inset)
	unity.showBanner()

func _on_banner_failed(message: String) -> void:
	push_warning("Unity banner failed: " + message)

func show_banner() -> void:
	if unity:
		unity.loadBanner(BANNER_PLACEMENT)

func hide_banner() -> void:
	if unity:
		unity.hideBanner()
