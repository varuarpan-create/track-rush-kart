extends Node
## Bottom banner ad for the Android build (Google AdMob).
## No-op on desktop and web. The banner is a native Android view placed at the
## bottom edge of the screen.

# Real AdMob banner unit ID (AdMob -> Apps -> Track Rush Kart -> Ad units -> Bottom Banner).
const BANNER_UNIT_ID := "ca-app-pub-7363700339147483/4466529352"

var _banner: AdView = null


func _ready() -> void:
	if OS.get_name() != "Android":
		return

	var init_listener := OnInitializationCompleteListener.new()
	init_listener.on_initialization_complete = func(
		_status: InitializationStatus
	) -> void:
		call_deferred("_load_banner")
	MobileAds.initialize(init_listener)


func _load_banner() -> void:
	if _banner != null:
		return
	var ad_size := AdSize.get_current_orientation_anchored_adaptive_banner_ad_size(
		AdSize.FULL_WIDTH
	)
	_banner = AdView.new(BANNER_UNIT_ID, ad_size, AdPosition.BOTTOM)

	var listener := AdListener.new()
	listener.on_ad_loaded = func() -> void:
		print("AdMob: banner loaded")
	listener.on_ad_failed_to_load = func(error: LoadAdError) -> void:
		print("AdMob: banner failed: ", error.message)
	_banner.ad_listener = listener
	_banner.load_ad(AdRequest.new())


func _exit_tree() -> void:
	if _banner != null:
		_banner.destroy()
		_banner = null
