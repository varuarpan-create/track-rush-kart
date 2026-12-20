extends Node
## Android only ads (Google AdMob): a bottom banner and an app open ad.
## No-op on desktop and web.

# Real AdMob ad unit IDs (AdMob -> Apps -> Track Rush Kart -> Ad units).
const BANNER_UNIT_ID := "ca-app-pub-7363700339147483/4466529352"
const APP_OPEN_UNIT_ID := "ca-app-pub-7363700339147483/1502967439"

# Google test ad unit IDs. Set USE_TEST_ADS to true to test the code path
# without real ad serving (real ads need the app linked to a store listing).
const USE_TEST_ADS := false
const TEST_BANNER_UNIT_ID := "ca-app-pub-3940256099942544/6300978111"
const TEST_APP_OPEN_UNIT_ID := "ca-app-pub-3940256099942544/9257395921"

# Minimum gap between two app open ads shown on app resume.
const APP_OPEN_COOLDOWN_MS := 180000

var _banner: AdView = null
var _app_open_ad: AppOpenAd = null
var _app_open_loader: AppOpenAdLoader = null
var _app_open_loading := false
var _app_open_shown_once := false
var _last_app_open_ms := -APP_OPEN_COOLDOWN_MS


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


func _notification(what: int) -> void:
	if OS.get_name() != "Android":
		return
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if _app_open_ad != null:
			if _app_open_shown_once:
				call_deferred("_maybe_show_app_open_ad", false)
		else:
			call_deferred("_load_app_open_ad")


func _banner_unit_id() -> String:
	return TEST_BANNER_UNIT_ID if USE_TEST_ADS else BANNER_UNIT_ID


func _app_open_unit_id() -> String:
	return TEST_APP_OPEN_UNIT_ID if USE_TEST_ADS else APP_OPEN_UNIT_ID


func _load_banner() -> void:
	if _banner != null:
		return
	var ad_size := AdSize.get_current_orientation_anchored_adaptive_banner_ad_size(
		AdSize.FULL_WIDTH
	)
	_banner = AdView.new(_banner_unit_id(), ad_size, AdPosition.BOTTOM)

	var listener := AdListener.new()
	listener.on_ad_loaded = func() -> void:
		print("AdMob: banner loaded")
	listener.on_ad_failed_to_load = func(error: LoadAdError) -> void:
		print("AdMob: banner failed: code=", error.code, " ", error.message)
	_banner.ad_listener = listener
	_banner.load_ad(AdRequest.new())


func _load_app_open_ad() -> void:
	if _app_open_ad != null or _app_open_loading:
		return
	_app_open_loading = true
	if _app_open_loader == null:
		_app_open_loader = AppOpenAdLoader.new()

	var callback := AppOpenAdLoadCallback.new()
	callback.on_ad_loaded = func(ad: AppOpenAd) -> void:
		_app_open_loading = false
		_app_open_ad = ad
		print("AdMob: app open loaded")
		_setup_app_open_callbacks()
		_maybe_show_app_open_ad(true)
	callback.on_ad_failed_to_load = func(error: LoadAdError) -> void:
		_app_open_loading = false
		print("AdMob: app open failed: code=", error.code, " ", error.message)
	_app_open_loader.load(_app_open_unit_id(), AdRequest.new(), callback)


func _setup_app_open_callbacks() -> void:
	if _app_open_ad == null:
		return
	var callbacks := FullScreenContentCallback.new()
	callbacks.on_ad_dismissed_full_screen_content = func() -> void:
		print("AdMob: app open dismissed")
		_destroy_app_open_ad()
		_load_app_open_ad()
	callbacks.on_ad_failed_to_show_full_screen_content = func(error: AdError) -> void:
		print("AdMob: app open show failed: ", error.message)
		_destroy_app_open_ad()
		_load_app_open_ad()
	_app_open_ad.full_screen_content_callback = callbacks


func _destroy_app_open_ad() -> void:
	if _app_open_ad != null:
		_app_open_ad.destroy()
		_app_open_ad = null


func _maybe_show_app_open_ad(is_first_load: bool) -> void:
	if _app_open_ad == null:
		return
	var now := Time.get_ticks_msec()
	if not is_first_load and now - _last_app_open_ms < APP_OPEN_COOLDOWN_MS:
		return
	_last_app_open_ms = now
	_app_open_shown_once = true
	print("AdMob: showing app open ad")
	_app_open_ad.show()


func _exit_tree() -> void:
	if _banner != null:
		_banner.destroy()
		_banner = null
	_destroy_app_open_ad()
