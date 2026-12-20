class_name StartIOAd
extends Node
## Godot 4 wrapper around the Start.io (StartApp) Android plugin.
## Android only. No-op on desktop and web.

signal banner_loaded
signal banner_failed(error)
signal interstitial_loaded
signal interstitial_failed(error)
signal interstitial_closed

var _plugin = null
var _configured := false

var instance = null

func _init():
	instance = self
	name = "StartIOAd"

func get_instance():
	return instance

func _ready() -> void:
	if OS.get_name() == "Android" and Engine.has_singleton("StartIOAd"):
		_initialize_plugin()
	else:
		push_warning("StartIOAd: Android only plugin")

func _initialize_plugin() -> void:
	_plugin = Engine.get_singleton("StartIOAd")
	if _plugin:
		_connect_signals()
		_configured = true
		print("StartIOAd: native plugin initialized")
	else:
		push_error("StartIOAd: failed to initialize native plugin")

func _connect_signals() -> void:
	_plugin.connect("onBannerAdLoaded", Callable(self, "_on_banner_loaded"))
	_plugin.connect("onBannerAdFailed", Callable(self, "_on_banner_failed"))
	_plugin.connect("onInterstitialAdLoaded", Callable(self, "_on_interstitial_loaded"))
	_plugin.connect("onInterstitialAdFailed", Callable(self, "_on_interstitial_failed"))
	_plugin.connect("onInterstitialAdClosed", Callable(self, "_on_interstitial_closed"))

func configure(app_id: String, test_mode: bool = true) -> void:
	if _plugin == null:
		push_error("StartIOAd: plugin not initialized")
		return
	_plugin.call("configureAds", app_id, test_mode)
	print("StartIOAd: configured with App ID: ", app_id, " test=", test_mode)

func show_banner(position: String = "bottom") -> void:
	if _plugin:
		_plugin.call("showBannerAd", position)
		print("StartIOAd: showing banner at ", position)

func hide_banner() -> void:
	if _plugin:
		_plugin.call("hideBannerAd")

func load_interstitial() -> void:
	if _plugin:
		_plugin.call("loadInterstitialAd")
		print("StartIOAd: loading interstitial")

func show_interstitial() -> void:
	if _plugin:
		_plugin.call("showInterstitialAd")
		print("StartIOAd: showing interstitial")

func is_ready() -> bool:
	return _configured

func _on_banner_loaded() -> void:
	banner_loaded.emit()

func _on_banner_failed(error) -> void:
	banner_failed.emit(error)

func _on_interstitial_loaded() -> void:
	interstitial_loaded.emit()

func _on_interstitial_failed(error) -> void:
	interstitial_failed.emit(error)

func _on_interstitial_closed() -> void:
	interstitial_closed.emit()
