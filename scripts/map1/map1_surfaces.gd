extends RefCounted
## How Map 1's materials answer light. **One place, so seven files cannot drift apart.**
##
## The city already knew what everything was made of: `map1_street.gd` has `GALVANISED`,
## `PORCELAIN` and `IRON`, five more files have `STEEL`, one has `BRASS`, one has `ENAMEL`. All of
## it was colour only. Every one of those surfaces was handed to a single vertex-colour material
## at roughness 0.83-0.95 with no metalness anywhere, so cast concrete, galvanised steel pipe and
## glazed porcelain all answered light identically. Two `metallic` assignments existed in the
## whole city and both were the one traffic mirror.
##
## That is also why the reflection work before this went nowhere. Screen-space reflections
## rendered byte-for-byte identical and the 32 reflection probes moved the windows by under four
## levels in 255 — not because the probes were wrong, but because **nothing in the city was smooth
## enough to reflect anything into.** A probe needs a surface that can show it.
##
## **The rules these values follow, rather than taste:**
##
## 1. `metallic` is a statement about conduction, not about shininess. It is 1.0 or 0.0, with
##    middling values reserved for a surface that is part metal and part not.
## 2. **Paint is a dielectric.** Painted steel is `metallic 0.0`: the light you see comes off the
##    paint, which is not a metal, and the steel under it never gets to be seen. This is the one
##    most often got wrong, and getting it wrong makes a painted guardrail look like bare chrome.
## 3. **Rust is a dielectric too.** Iron oxide does not conduct the way iron does, so a rusted
##    grate is `metallic 0.0` and rough — which is to say, it keeps the matte look it already has
##    and is deliberately left alone here.
## 4. Roughness goes up with weathering and down with polish or glaze, and a real outdoor surface
##    is rarely under 0.1.
##
## **Provenance, honestly.** These are baselines, not measurements I took. Roblox's material table
## gives painted metal roughness 0.3 / metalness 0.0 and polished metals 0.2-0.3 / metalness 1.0,
## and both it and Unreal's documentation describe their figures as a starting point rather than
## measured values. The weathering offsets on top (galvanised sheet is spangled and dull, not
## polished) are mine. Codex has been asked for measured roughness for galvalume sheet, aluminium
## sash, polycarbonate sheet and glazed kawara tile; where it returns real numbers, they replace
## these.
##
## Every class keeps `vertex_color_use_as_albedo`, so these drop into the existing vertex-coloured
## meshes without touching one colour. Only the response to light changes.
##
## Materials are cached per class and shared, so a city with hundreds of streets holds one
## StandardMaterial3D per class rather than one per street.

## Galvanised or Galvalume steel sheet, steel pipe, pole bands and clamps, cross-arms. Hot-dip
## galvanising leaves a spangled, slightly chalky surface, so it is a real metal but a dull one.
const GALVANISED_ROUGH := 0.42
## Brushed stainless: handrails, gate leaves, letterbox fronts. Brushed, so not a mirror.
const STAINLESS_ROUGH := 0.22
## Anodised aluminium window sash. Near-universal in Japanese houses and satin rather than bright.
const ALUMINIUM_ROUGH := 0.35
## Brass fittings indoors, lacquered and handled.
const BRASS_ROUGH := 0.30
## Paint and enamel over steel: guardrails, painted poles, vending machine bodies, enamel signage.
## `metallic 0.0` on purpose — see rule 2 above.
const PAINTED_ROUGH := 0.30
## Glazed porcelain: overhead line insulators, glazed roof tile. A fired glaze is glassy.
const GLAZED_ROUGH := 0.18
## Polycarbonate corrugated sheet over a carport, acrylic sign faces, moulded plastic housings.
const PLASTIC_ROUGH := 0.12
## Cut and polished granite: kerbstones, entrance thresholds, plaza paving.
const POLISHED_STONE_ROUGH := 0.25
## Granite left out in the weather for decades: a roadside shrine, an old gatepost, a worn step.
## Between polished stone and the city's matte default, because that is where weathered granite
## sits — it has lost its polish but it is still stone, not render.
const WEATHERED_STONE_ROUGH := 0.62
## A lived-on indoor floor: lacquered boards or cushion-floor vinyl, waxed but walked on.
const INDOOR_FLOOR_ROUGH := 0.28
## Glazed ceramic tile in a porch or a wet room.
const TILE_ROUGH := 0.16

static var _cache: Dictionary = {}


## A material class by name. Returns the one shared instance, so callers may not mutate it.
##
## Names: `galvanised`, `stainless`, `aluminium`, `brass`, `painted`, `glazed`, `plastic`,
## `polished_stone`, `indoor_floor`, `tile`. An unknown name returns `matte` rather than null, so
## a typo shows up as an unchanged surface rather than an invisible mesh.
static func of(which: String) -> StandardMaterial3D:
	if _cache.has(which): return _cache[which]
	var material := StandardMaterial3D.new()
	# The meshes carry their colour in their vertices, exactly as before.
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	match which:
		"galvanised":
			material.metallic = 1.0
			material.roughness = GALVANISED_ROUGH
		"stainless":
			material.metallic = 1.0
			material.roughness = STAINLESS_ROUGH
		"aluminium":
			material.metallic = 1.0
			material.roughness = ALUMINIUM_ROUGH
		"brass":
			material.metallic = 1.0
			material.roughness = BRASS_ROUGH
		# Paint, enamel, glaze, plastic, stone and floors are all dielectrics: metalness stays 0
		# and only the roughness moves. `metallic_specular` lifts how strongly a dielectric
		# answers a glancing reflection; 0.5 is Godot's default and these sit a little above it
		# where the surface is genuinely glassy.
		"painted":
			material.roughness = PAINTED_ROUGH
		"glazed":
			material.roughness = GLAZED_ROUGH
			material.metallic_specular = 0.6
		"plastic":
			material.roughness = PLASTIC_ROUGH
			material.metallic_specular = 0.6
		"polished_stone":
			material.roughness = POLISHED_STONE_ROUGH
		"weathered_stone":
			material.roughness = WEATHERED_STONE_ROUGH
		"indoor_floor":
			material.roughness = INDOOR_FLOOR_ROUGH
		"tile":
			material.roughness = TILE_ROUGH
			material.metallic_specular = 0.6
		_:
			# Unchanged from the city's long-standing value, so an unknown name is a no-op.
			material.roughness = 0.92
	_cache[which] = material
	return material


## Every class this module knows, for a check that wants to assert the set rather than guess it.
static func classes() -> Array:
	return [
		"galvanised", "stainless", "aluminium", "brass", "painted",
		"glazed", "plastic", "polished_stone", "weathered_stone", "indoor_floor", "tile",
	]
