extends RefCounted

## Player settings that outlive a session (user://shinrai_settings.cfg). Today: how edges are
## smoothed. Static, loaded by path like shinrai_load_state.gd; no autoload.
##
## Anti-aliasing is fixed for a session: the boot applies the saved choice before any park
## material exists, so the game prepares one set of render pipelines and no more. On this
## driver the temporal mode's motion-vector pipelines cost about 5 GB of memory in the park,
## which is why the mode is a setting. The edge filter is a cheap post-process and applies at once.

const PATH := "user://shinrai_settings.cfg"
const AA_MODES: Array[String] = ["off", "msaa2", "msaa4", "msaa8", "msaa9", "msaa12", "taa"]
const AA_LABELS: Array[String] = ["OFF", "2X", "4X", "8X", "9X", "12X", "TAA"]
const FILTERS: Array[String] = ["none", "fxaa", "smaa"]
const FILTER_LABELS: Array[String] = ["NONE", "FXAA", "SMAA"]
const DEFAULT_AA := "msaa4"
## In-raid HUD style (owner, 2026-11-13): Standard shows the compass and health only when they
## matter, Minimal shows nothing but the world, Tactical keeps both on.
const HUD_STYLES: Array[String] = ["standard", "minimal", "tactical"]
const HUD_LABELS: Array[String] = ["STANDARD", "MINIMAL", "TACTICAL"]
static var saved_hud := "standard"
## FXAA by default: measured in the park it cuts leaf and cut-out shimmer by about a quarter
## on top of 4X at no frame cost (tests/probe_shimmer.gd, 2026-11-11).
const DEFAULT_FILTER := "fxaa"

## Field of view when not aiming (2026-12-16), shown like Battlefield in HORIZONTAL degrees.
## The camera keeps height, so hip_fov_v() turns it into vertical degrees with the window's
## real shape. 90 across is Battlefield 6's default and 58.7 vertical at 16:9 (= player.gd
## HIP_FOV). Aiming views and sights do not read it.
const FOV_MIN := 80
const FOV_MAX := 110
const DEFAULT_FOV := 90
static var saved_fov := DEFAULT_FOV

## What the menu shows and the file holds.
static var saved_aa := DEFAULT_AA
static var saved_filter := DEFAULT_FILTER
## What this session renders with (set once, at boot).
static var session_aa := DEFAULT_AA
static var _loaded := false


static func load_settings() -> void:
	if _loaded: return
	_loaded = true
	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		var aa := str(file.get_value("graphics", "anti_aliasing", DEFAULT_AA))
		var filter := str(file.get_value("graphics", "edge_filter", DEFAULT_FILTER))
		saved_aa = aa if AA_MODES.has(aa) else DEFAULT_AA
		saved_filter = filter if FILTERS.has(filter) else DEFAULT_FILTER
		var hud := str(file.get_value("interface", "hud_style", "standard"))
		saved_hud = hud if HUD_STYLES.has(hud) else "standard"
		saved_fov = clampi(int(file.get_value("interface", "field_of_view", DEFAULT_FOV)), FOV_MIN, FOV_MAX)
	session_aa = saved_aa


static func _save() -> void:
	var file := ConfigFile.new()
	file.load(PATH)
	file.set_value("graphics", "anti_aliasing", saved_aa)
	file.set_value("graphics", "edge_filter", saved_filter)
	file.set_value("interface", "hud_style", saved_hud)
	file.set_value("interface", "field_of_view", saved_fov)
	file.save(PATH)


static func fov() -> int:
	load_settings()
	return saved_fov


## Saved and used at once: the camera reads it every frame. A gun already in the hands keeps the
## idle hold it was framed with until it is next drawn.
static func set_fov(degrees: float) -> void:
	load_settings()
	var wanted := clampi(roundi(degrees), FOV_MIN, FOV_MAX)
	if wanted == saved_fov: return
	saved_fov = wanted
	_save()


## Width / height of the game window, 16:9 if it cannot be read.
static func window_aspect() -> float:
	var loop := Engine.get_main_loop() as SceneTree
	if loop == null or loop.root == null: return 16.0 / 9.0
	var size: Vector2 = loop.root.get_visible_rect().size
	return size.x / size.y if size.x > 1.0 and size.y > 1.0 else 16.0 / 9.0


## The not-aiming field of view in VERTICAL degrees for a screen of `aspect` (width / height;
## 0 = the game window). 90 across at 16:9 gives 58.7.
static func hip_fov_v(aspect: float = 0.0) -> float:
	load_settings()
	var shape := clampf(aspect if aspect > 0.0 else window_aspect(), 1.0, 4.0)
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(float(saved_fov)) * 0.5) / shape))


static func hud_index() -> int:
	load_settings()
	return maxi(0, HUD_STYLES.find(saved_hud))


## Saved and used at once.
static func set_hud(index: int) -> void:
	load_settings()
	saved_hud = HUD_STYLES[clampi(index, 0, HUD_STYLES.size() - 1)]
	_save()


static func hud_style() -> String:
	load_settings()
	return saved_hud


static func aa_index() -> int:
	load_settings()
	return maxi(0, AA_MODES.find(saved_aa))


static func filter_index() -> int:
	load_settings()
	return maxi(0, FILTERS.find(saved_filter))


## Saved now, used from the next launch.
static func set_aa(index: int) -> void:
	load_settings()
	saved_aa = AA_MODES[clampi(index, 0, AA_MODES.size() - 1)]
	_save()


## Saved and applied to the main view at once.
static func set_filter(index: int) -> void:
	load_settings()
	saved_filter = FILTERS[clampi(index, 0, FILTERS.size() - 1)]
	_save()
	var loop := Engine.get_main_loop() as SceneTree
	if loop != null: apply(loop.root)


static func session_uses_taa() -> bool:
	load_settings()
	return session_aa == "taa"


static func session_msaa() -> int:
	load_settings()
	return {"msaa2": Viewport.MSAA_2X, "msaa4": Viewport.MSAA_4X, "msaa8": Viewport.MSAA_8X, "msaa9": Viewport.MSAA_8X, "msaa12": Viewport.MSAA_8X}.get(session_aa, Viewport.MSAA_DISABLED)


## Graphics cards stop at 8 samples a pixel. 9X and 12X reach their sample counts by also
## drawing the picture larger and shrinking it: 8 samples on 1.125 or 1.5 times the pixels.
static func session_scale() -> float:
	load_settings()
	return {"msaa9": sqrt(9.0 / 8.0), "msaa12": sqrt(12.0 / 8.0)}.get(session_aa, 1.0)


## Writes this session's smoothing to a view (the main view at boot, and wherever the
## park re-asserts its render settings).
static func apply(view: Viewport) -> void:
	if view == null: return
	load_settings()
	var msaa := session_msaa()
	var taa := session_uses_taa()
	var filter: int = {"fxaa": Viewport.SCREEN_SPACE_AA_FXAA, "smaa": Viewport.SCREEN_SPACE_AA_SMAA}.get(saved_filter, Viewport.SCREEN_SPACE_AA_DISABLED)
	if view.msaa_3d != msaa: view.msaa_3d = msaa
	if view.use_taa != taa: view.use_taa = taa
	if view.screen_space_aa != filter: view.screen_space_aa = filter
