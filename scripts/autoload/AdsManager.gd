extends Node
## Android only ads (Google AdMob): one bottom banner and one app open ad.
## No-op on desktop and web.
##
## Guardrails:
##  - The app open ad shows ONCE per app session, on cold start only. No resume,
##    focus, navigation, frame loop or timer can show it again.
##  - One banner only, anchored at the BOTTOM. Its height is reported as a bottom
##    inset so the UI shrinks and nothing overlaps it.
##  - No mid-game, retry or other full-screen ad formats exist.

signal banner_inset_changed(inset: float)

# Real AdMob ad unit IDs (AdMob -> Apps -> Track Rush Kart -> Ad units).
const BANNER_UNIT_ID := "ca-app-pub-7363700339147483/4466529352"
const APP_OPEN_UNIT_ID := "ca-app-pub-7363700339147483/1502967439"

# Google test ad unit IDs. Set USE_TEST_ADS to true to test the code path
# without real ad serving (real ads need the app linked to a store listing).
const USE_TEST_ADS := false
const TEST_BANNER_UNIT_ID := "ca-app-pub-3940256099942544/6300978111"
const TEST_APP_OPEN_UNIT_ID := "ca-app-pub-3940256099942544/9257395921"

## True after the app open ad was shown in this app session. Never reset.
var hasShownOpenAdThisSession := false

## Bottom space reserved for the banner, in UI (canvas) units. 0 when no banner.
var banner_inset: float = 0.0

var _banner: AdView = null
var _banner_loading := false
var _app_open_ad: AppOpenAd = null
var _app_open_loader: AppOpenAdLoader = null
var _app_open_loading := false


func _ready() -> void:
	if OS.get_name() != "Android":
		return

	var init_listener := OnInitializationCompleteListener.new()
	init_listener.on_initialization_complete = func(
		_status: InitializationStatus
	) -> void:
		print("AdMob: initialized")
		call_deferred("_load_banner")
		call_deferred("_load_app_open_ad")
	MobileAds.initialize(init_listener)


func _banner_unit_id() -> String:
	return TEST_BANNER_UNIT_ID if USE_TEST_ADS else BANNER_UNIT_ID


func _app_open_unit_id() -> String:
	return TEST_APP_OPEN_UNIT_ID if USE_TEST_ADS else APP_OPEN_UNIT_ID


# ------------------------------------------------------------------- bottom banner
func _load_banner() -> void:
	if _banner != null or _banner_loading:
		return
	_banner_loading = true
	var ad_size := AdSize.get_current_orientation_anchored_adaptive_banner_ad_size(
		AdSize.FULL_WIDTH
	)
	_banner = AdView.new(_banner_unit_id(), ad_size, AdPosition.BOTTOM)

	var listener := AdListener.new()
	listener.on_ad_loaded = func() -> void:
		_banner_loading = false
		print("AdMob: banner loaded")
		call_deferred("_update_banner_inset")
	listener.on_ad_failed_to_load = func(error: LoadAdError) -> void:
		_banner_loading = false
		print("AdMob: banner failed: code=", error.code, " ", error.message)
		_set_banner_inset(0.0)
	_banner.ad_listener = listener
	_banner.load_ad(AdRequest.new())


## Measure the loaded banner and reserve that much space at the bottom of the UI.
func _update_banner_inset() -> void:
	if _banner == null:
		_set_banner_inset(0.0)
		return
	var height_dp := float(_banner.get_height())
	if height_dp <= 0.0:
		height_dp = float(_banner.ad_size.height)
	if height_dp <= 0.0:
		return
	var density := float(DisplayServer.screen_get_dpi()) / 160.0
	if density < 1.0:
		density = 1.0
	var win_size := Vector2(get_window().size)
	var canvas_size := get_viewport().get_visible_rect().size
	var px_per_unit := win_size.y / maxf(1.0, canvas_size.y)
	if px_per_unit <= 0.0:
		px_per_unit = 1.0
	var inset := ceilf(height_dp * density / px_per_unit) + 8.0
	_set_banner_inset(inset)


func _set_banner_inset(value: float) -> void:
	if is_equal_approx(value, banner_inset):
		return
	banner_inset = value
	banner_inset_changed.emit(banner_inset)


# ----------------------------------------------------------- app open ad (once)
func _load_app_open_ad() -> void:
	if hasShownOpenAdThisSession or _app_open_ad != null or _app_open_loading:
		return
	_app_open_loading = true
	if _app_open_loader == null:
		_app_open_loader = AppOpenAdLoader.new()

	var callback := AppOpenAdLoadCallback.new()
	callback.on_ad_loaded = func(ad: AppOpenAd) -> void:
		_app_open_loading = false
		if hasShownOpenAdThisSession:
			ad.destroy()
			return
		_app_open_ad = ad
		print("AdMob: app open loaded")
		_show_app_open_once()
	callback.on_ad_failed_to_load = func(error: LoadAdError) -> void:
		_app_open_loading = false
		print("AdMob: app open failed: code=", error.code, " ", error.message)
	_app_open_loader.load(_app_open_unit_id(), AdRequest.new(), callback)


func _show_app_open_once() -> void:
	if _app_open_ad == null or hasShownOpenAdThisSession:
		return
	hasShownOpenAdThisSession = true
	var callbacks := FullScreenContentCallback.new()
	callbacks.on_ad_dismissed_full_screen_content = func() -> void:
		print("AdMob: app open dismissed")
		_destroy_app_open_ad()
	callbacks.on_ad_failed_to_show_full_screen_content = func(error: AdError) -> void:
		print("AdMob: app open show failed: ", error.message)
		_destroy_app_open_ad()
	_app_open_ad.full_screen_content_callback = callbacks
	print("AdMob: showing app open ad (once per session)")
	_app_open_ad.show()


func _destroy_app_open_ad() -> void:
	if _app_open_ad != null:
		_app_open_ad.destroy()
		_app_open_ad = null


func _exit_tree() -> void:
	if _banner != null:
		_banner.destroy()
		_banner = null
	_destroy_app_open_ad()
