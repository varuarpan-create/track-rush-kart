class_name UnityAdsManager
extends Node
## UnityAdsManager — wraps the Unity Ads Godot plugin.
## Banner at bottom edge, app-open ad once per session. No mid-game/retry/pause/timer ads.

const UNITY_GAME_ID := "800545059"
const TEST_MODE := true
const INTERSTITIAL_PLACEMENT := "Interstitial_Android"
const BANNER_PLACEMENT := "Banner_Android"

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
	unity.game_id = UNITY_GAME_ID
	unity.test_mode = TEST_MODE
	unity.interstitial_id = INTERSTITIAL_PLACEMENT
	unity.banner_id = BANNER_PLACEMENT
	unity.initialized.connect(_on_initialized)
	unity.ad_loaded.connect(_on_ad_loaded)
	unity.ad_failed.connect(_on_ad_failed)
	unity.banner_loaded.connect(_on_banner_loaded)
	unity.banner_failed.connect(_on_banner_failed)
	add_child(unity)
	print("UnityAds: init started game_id=", UNITY_GAME_ID, " test_mode=", TEST_MODE)

func _on_initialized(success: bool) -> void:
	print("UnityAds: initialized success=", success)
	if not success:
		print("UnityAds: init failed")
		return
	# App-open ad once per session.
	if not hasShownOpenAdThisSession:
		hasShownOpenAdThisSession = true
		print("UnityAds: loading app-open placement=", INTERSTITIAL_PLACEMENT)
		unity.loadAd(INTERSTITIAL_PLACEMENT)
	# Load the bottom banner.
	print("UnityAds: loading banner placement=", BANNER_PLACEMENT)
	show_banner()

func _on_ad_loaded(placement_id: String) -> void:
	print("UnityAds: ad loaded placement=", placement_id)
	if placement_id == INTERSTITIAL_PLACEMENT and not _interstitial_ready:
		_interstitial_ready = true
		print("UnityAds: showing app-open placement=", placement_id)
		unity.showAd(placement_id)

func _on_ad_failed(message: String) -> void:
	print("UnityAds: ad failed message=", message)
	push_warning("Unity ad failed: " + message)

func _on_banner_loaded(placement_id: String) -> void:
	print("UnityAds: banner loaded placement=", placement_id)
	banner_inset = 60.0
	banner_inset_changed.emit(banner_inset)
	unity.showBanner()

func _on_banner_failed(message: String) -> void:
	print("UnityAds: banner failed message=", message)
	push_warning("Unity banner failed: " + message)

func show_banner() -> void:
	if unity:
		unity.loadBanner(BANNER_PLACEMENT)

func hide_banner() -> void:
	if unity:
		unity.hideBanner()
