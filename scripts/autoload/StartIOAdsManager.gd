extends Node
## Android only ads (Start.io / StartApp): one bottom banner and one app-open style ad.
## No-op on desktop and web. Works without a store listing (unpublished apps allowed).
##
## Guardrails:
##  - The full-screen ad shows ONCE per app session, on cold start only.
##  - One banner only, anchored at the BOTTOM. A fixed bottom inset keeps the UI
##    above it so nothing overlaps HUD, score, steering or nitro.
##  - No mid-game, retry or other full-screen ad formats.

signal banner_inset_changed(inset: float)

# Start.io App ID. Replace with your own App ID from portal.start.io for real ads.
# Demo App ID 205489527 is Start.io's public test id.
const STARTIO_APP_ID := "211818350"
# Test mode must be false in production or the app will not monetize.
const STARTIO_TEST_MODE := false

const BANNER_INSET := 90.0

var hasShownOpenAdThisSession := false
var banner_inset: float = 0.0

var _startio = null
var _banner_shown := false
var _interstitial_ready := false


func _ready() -> void:
	if OS.get_name() != "Android":
		return
	if not Engine.has_singleton("StartIOAd"):
		push_warning("StartIOAdsManager: Start.io plugin not available")
		return
	_startio = Engine.get_singleton("StartIOAd")
	if _startio == null:
		return
	_startio.connect("banner_loaded", Callable(self, "_on_banner_loaded"))
	_startio.connect("banner_failed", Callable(self, "_on_banner_failed"))
	_startio.connect("interstitial_loaded", Callable(self, "_on_interstitial_loaded"))
	_startio.connect("interstitial_failed", Callable(self, "_on_interstitial_failed"))
	_startio.connect("interstitial_closed", Callable(self, "_on_interstitial_closed"))
	call_deferred("_configure")


func _configure() -> void:
	if _startio == null:
		return
	_startio.configure(STARTIO_APP_ID, STARTIO_TEST_MODE)
	call_deferred("_show_banner")
	call_deferred("_load_interstitial")


func _show_banner() -> void:
	if _startio == null or _banner_shown:
		return
	_banner_shown = true
	_startio.show_banner("bottom")
	_set_banner_inset(BANNER_INSET)


func _load_interstitial() -> void:
	if _startio == null or hasShownOpenAdThisSession:
		return
	_startio.load_interstitial()


func _on_banner_loaded() -> void:
	print("Start.io: banner loaded")
	_set_banner_inset(BANNER_INSET)


func _on_banner_failed(error) -> void:
	print("Start.io: banner failed: ", error)
	_set_banner_inset(0.0)


func _on_interstitial_loaded() -> void:
	_interstitial_ready = true
	print("Start.io: interstitial loaded")
	_show_interstitial_once()


func _on_interstitial_failed(error) -> void:
	print("Start.io: interstitial failed: ", error)


func _show_interstitial_once() -> void:
	if _startio == null or hasShownOpenAdThisSession or not _interstitial_ready:
		return
	hasShownOpenAdThisSession = true
	print("Start.io: showing interstitial (once per session)")
	_startio.show_interstitial()


func _on_interstitial_closed() -> void:
	print("Start.io: interstitial closed")
	_interstitial_ready = false


func _set_banner_inset(value: float) -> void:
	if is_equal_approx(value, banner_inset):
		return
	banner_inset = value
	banner_inset_changed.emit(banner_inset)


func _exit_tree() -> void:
	if _startio != null:
		_startio.hide_banner()
