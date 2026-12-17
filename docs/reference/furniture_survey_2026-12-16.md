# Map 1 interior furniture survey (read-only, 2026-12-16)

No Godot or Blender was run and no files were edited. Line numbers are as of today. All paths are relative to the repo root `C:\Users\hp\OneDrive\Documenti\GitHub\shinrai`.

Triangle counts come from the glTF accessors (`python -I`, script at `C:\Users\hp\AppData\Local\Temp\claude\s\811824699872\scratchpad\gltf_stats.py`). Sizes marked "local" are the union of mesh bounds **without** node transforms, so for multi-node files treat them as rough; README sizes win.

---

## 1. How Map 1's enterable houses get their insides today

### The chain
1. `scripts/map1/map1_world.gd:306-312` `site(index)` calls `HouseRules.plan()` and caches the plan.
   - This is the one point where both LOOK (`_prepare` :744-758, `HouseKit.build_look`) and FULL (`_to_full` :818-840, `HouseKit.build`) read the same `plan.spec`.
   - The ramen fitout decorates the plan here (:309-310).
   - The coffee shop 188 craft is the exception: it installs on FULL only (:826-831), with no collision.
2. `scripts/map1/map1_house_rules.gd` `plan()` :108 and `_on_side` :189.
   - The floor plans are `_hall_plan` :348, `_back_plan` :475 and `_one_room` :589.
   - They set `layout.rooms` (`{name, floor, rect, door, own_door, leads_on, entry}`), plus `layout.genkan`, `genkan_free_x`, `route`, `low` and `stair`.
3. `map1_house_rules.gd:667-817` `_finish()` builds the context dict `c` (:744-775) and calls `Dress.dress(c)` (:779).
   - It also chooses the locked room (:730-741).
   - Loot is **one marker at the centre of each non-small room** (:780-784; tier `locked_room` or `ordinary`).
   - The spec carries `blocks`, `drums`, `signs`, `counters` and so on (:785-809).
4. `scripts/map1/map1_house_dress.gd:219-251` `dress(c)` runs, in order: `_colours`, `_uses` :536, `_choose_balcony`, `_windows`, `_fixtures` :857, `_roof`, `_entrance`, `_balcony`, `_plot`, and then `UpstairsCafe.fit_out` or `_shop_front`.
5. `scripts/interior_kit/house_kit.gd` turns the spec into geometry:
   - **`blocks`** (:541-546): `[centre, size, colour, solid, yaw]`. A flat-colour box goes into the one shell mesh, with an optional box collider.
   - **`drums`** (:551-565): prisms.
   - **`appended`** (:642-705): `[Mesh, Transform3D, Material, optional Vector3 collision box]`. Real UV'd meshes are merged into the house mesh, one surface per material. They are counted in triangles (:719) and drawn identically in LOOK and FULL.
   - **Loot markers** (:595-604): `Marker3D` in group `interior_loot_anchors`, FULL only.

### How rooms are known (`_uses`, dress :536-579)
- **Ground floor:** the largest room gets `use = "living"`, which is also the kitchen. The plan's `shop_room` gets `"shop"`. Glass-front trades (konbini, grocer, rice and liquor) mark the largest front room `glass_front` (:549-553).
- **Washitsu:** the first ground room that has its own door, is not the entry and is not locked becomes `"washitsu"`. Chance by kind: timber 0.85, shop 0.4, house 0.6. Its door becomes a fusuma (:561-572).
- **Wet strip:** `_wet` :582-647 cuts a 1.75 m strip off a ground room. It makes small rooms `bath` (1.7 m), `toilet` (1.1 m) and, where there is room, `store`, each with its own partitions and door (:611-628).
- **Upper floor:** rooms with no use are treated as `"bedroom"` (:896). Leftover ground rooms default to `"room"`.
- **Genkan:** `layout.genkan` (Rect2) and `layout.genkan_free_x`. Named trades with no washitsu get no shoe cupboard (:859-889).

### What each room gets now (`_fixtures`, dress :857-949)
Everything below is a flat-colour box from `_on_plan` or `_on_wall`: CABINET `#d1ccbf`, STEEL, TATAMI, FUSUMA, SANITARY.

| Room | Contents | Lines |
|---|---|---|
| Genkan | One shoe cupboard, 0.35 × ≤1.1 × 0.92 m | :884-889 |
| Living | One kitchen counter, 2.4 or 1.8 × 0.62 × 0.82 m, a 4 cm steel slab on top, and an overhead cupboard box. Published as `c.counters` with frame, top, headroom and block range, for adapters. **No fridge, hob, sink, table, sofa or TV.** | :897-934 |
| Washitsu | Tatami slab (12 mm) and an oshiire made of 3 boxes (1.7 × 0.85 × 2.38 m) | :935-944 |
| Bedroom (upper) | One 1.6 × 0.6 × 2.3 m box ("wardrobe") | :945-949 |
| Bath | One 0.75 × 0.55 m box | :632 |
| Toilet | Two boxes | :633 |
| Store | Two shelf slabs | :634 |
| "room" (other ground rooms) | **Nothing** | — |
| "shop" | **Nothing**, even behind glass fronts | — |
| Upstairs café (box near (175.07, 503.43)) | Box/drum counter and stools. **Always on** when it fits (dress :233-234); it is not behind a flag. | `map1_upstairs_cafe.gd:17-23` |
| Ramen 185 | Real fitout (bench with recessed hob, hood, pots, joinery cabinets, sink, dish rack, all in `appended`) | `map1_ramen_fitout.gd:475-604`. Flag `ramen_fitout` defaults to **false** (`map1_blockout.gd:145`) |
| Coffee 188 | Espresso and pastry GLBs on the counter | `map1_original_cafe_craft.gd:45`. Flag `original_cafe_craft` defaults to **false** (`map1_blockout.gd:130`) |

The doc header (dress :21-22) matches this. So the owner's "pretty much nothing inside" is accurate: at most 3 to 5 grey boxes per house, with no lighting cue that they are furniture.

### Where a furnishing step should hook in
**Preferred:** a new `map1_house_furnish.gd`, called from `map1_house_rules.gd:_finish` right after `Dress.dress(c)` (:779) and before loot and spec are assembled (:780).
- At that point it has `c.rooms` with uses, `c.counters`, `c.doors`, `c.windows`, `c.layout.route`, `c.look` (the seeded RNG) and `Dress._keep_clear`/`_place` (dress :442-498, static and reusable).
- It writes into `c.blocks`, `c.drums`, or a new `c.appended` that becomes `spec["appended"]`. Note that `_finish` does not copy `appended` today; add it next to :799.
- It can also replace the centre-of-room loot markers (:780-784) with container-anchored ones (`{floor, at, tier, container: "fridge"}`) and so on.
- Because this is inside the plan, LOOK and FULL stay face-identical by construction. That is the rule the ramen fitout documents (`map1_ramen_fitout.gd:11-16`, `map1_world.gd:297-305`).

**Alternatives and what to avoid:**
- Extending `Dress._fixtures` in place (:857). It works, but the file is already 2,100 lines.
- Do not install furniture at `_to_full` the way café 188 does. It breaks SAME_PICTURE and is FULL-only.
- **Cost note:** `appended` meshes go into every LOOK house within 250 m (up to 520 houses). Heavy GLBs (20k-triangle fridge, 22k-triangle chair) need either a low-triangle LOOK variant or a FULL-only route for small items that cannot be seen through windows. Measure before choosing.

---

## 2. Every furniture and fixture source usable indoors

### 2a. GLB models
All triangle counts are measured.

| Model | Pieces | Tris | Size | Material | Licence | Used now | Fit |
|---|---|---|---|---|---|---|---|
| `assets/home_base/apartment/fridge_v1.glb` | 2-door fridge. **Separate nodes:** `RefrigeratorDoor`, `FreezerDoor`, hinges, gaskets, handles, `InteriorLiner` | 20,688 (44 meshes) | 0.75 × 1.70 × 0.70 m (README) | 9 scalar PBR materials, rounded, real hardware | Original Blender (`tools/home_base/build_apartment_fridge.py`); README provenance | `apartment_storage_furniture.gd:86` (home base) | **Best fridge.** The doors are already separate nodes, so a hinge pivot could open them. Natural loot container. A bit western/olive; recolour to white or silver |
| `assets/home_base/apartment/kitchenette_v1.glb` | Counter, basin cutout, tap, hob glass, stone top, walnut doors | 13,800 (6 meshes, one per material) | 2.60 × 0.65 m, top 0.97 m (README) | Polyhaven wood scans plus generated honed stone; good | Original plus CC0 wood | `apartment_house.gd:313` | Kitchen. Fronts are merged, so it cannot open; loot must use volumes. Fixed 2.6 m length vs Map 1's 1.8 or 2.4 m slots |
| `assets/home_base/apartment/accessory_drawers_v1.glb` | 3-drawer chest with pulls | 7,520 | ~0.95 × 0.96 × 0.73 m | Wood scans, sage enamel | Original | `apartment_storage_furniture.gd:76` | Bedroom, garage. Drawer loot (merged) |
| `assets/home_base/apartment/gear_bench_v1.glb` | Workbench, mat, closed tool case, task lamp | 11,732 | 2.25 × 0.70 m, top 0.91 m | Good | Original | `apartment_storage_furniture.gd:11` | Garage or shed. Toolbox loot. Olive work mat reads military |
| `assets/shinrai/interiors/polyhaven/modern_wooden_cabinet` (gltf) | Low sideboard | 24,976 | 2.44 × 0.68 × 0.68 m | PBR 1k | CC0 (`LICENSE.txt`) | `midori_interiors.gd:112` (neon street) | Living: TV board or sideboard; drawer loot. High triangle count for its size |
| `.../polyhaven/painted_wooden_nightstand` | Bedside drawer | 470 | 0.51 × 0.66 × 0.63 m | PBR 1k | CC0 | same | Bedroom. Cheap |
| `.../polyhaven/dining_table` | Western dining table | 1,048 | 2.26 × 0.88 × 1.39 m (too big for a Japanese LDK; scale or pick another) | PBR 1k | CC0 | same | Living/dining |
| `.../polyhaven/dining_chair_02` | Chair | **22,013** | 0.43 × 0.97 × 0.58 m | PBR 1k | CC0 | same | Too heavy for ×4 per house in LOOK |
| `.../polyhaven/Sofa_01` | Sofa | 4,101 | 1.57 × 0.80 × 0.66 m | PBR 1k | CC0 | midori_interiors, home base | Living |
| `.../polyhaven/modern_ceiling_lamp_01` | Pendant | 5,602 | 0.43 × 0.95 m | PBR | CC0 | midori_interiors | Living (Japanese homes more often have a flush round ceiling light) |
| `.../polyhaven/pachira_aquatica_01` | Potted plant | **76,914** | 1.1 × 1.9 m | PBR | CC0 | midori_interiors | Living. Far too heavy for LOOK |
| `.../polyhaven/exterior_aircon_unit` | Outdoor AC unit | 18,986 | 0.8 × 0.93 × 0.37 m | PBR | CC0 | — | Exterior only |
| `assets/shinrai/buildings/clubhouse_washroom/toilet/midori_toilet_lod0.glb` | Toilet | 5,998 | 0.40 × 0.52 × 0.73 m | 1 scalar material | Meshy-generated (clubhouse) | `midori_clubhouse_cafeteria.gd:706` | Toilet room |
| `.../clubhouse_washroom/basin/midori_basin_lod0.glb` | Wash basin | 4,498 | 0.55 × 0.57 × 0.49 m | 2 scalar materials | Meshy | same | Wet room (senmenjo) |
| `assets/shinrai/streets/midori_shop_craft/artisan_espresso.glb` | Espresso machine | 13,988 | 0.82 × 0.48 × 0.42 m | 9 materials | Original | café 188 adapter (off), midori café | Café |
| `.../midori_shop_craft/artisan_pastry.glb` | Pastry item | 2,588 | 0.20 m | — | Original | same | Café case |
| `assets/shinrai/streets/midori_frontage_construction/mori_bentwood_chair.glb` | Bentwood chair | 4,752 | 0.44 × 0.80 × 0.49 m | 2 textures | Original | `midori_cafe_layout.gd` | Café, kissa, dining |
| `assets/shinrai/parks/.../neon_vending/vending_cyberpunk.glb` | Vending machine | 14,767 | 0.87 × 1.83 (chassis) × 0.67 m | Full PBR, 9 images | **No licence file**; owner question open (`tests/probe_vending_record.gd:6-8`) | park, clubhouse, midori shop streets | See section 5 |
| `.../recycling_cyberpunk.glb` | Recycling station | 15,370 | 1.2 × 1.28 × 0.79 m | PBR | as above | park, street furniture | Beside vending |

### 2b. Procedural sources
Subagent read, spot-checked.

- **`scripts/midori_fukumaru_furniture.gd`** (caller `midori_fukumaru_apartments.gd:74` ← `midori_near_city_ramen.gd:58`; not Map 1). **Best procedural home set.**

  | Piece | Function / line | Size |
  |---|---|---|
  | Futon on mats, or bed with drawer base | `_bed` :82-111 | 0.94 × 1.9 m futon; bed 1.0-1.38 × 2.0 m |
  | Cupboard, wardrobe, shoe chest, bedside (doors and handles) | `_cupboard` :113 | e.g. 1.22 × 0.55 × 1.99 m |
  | Table or chabudai (0.30 m high) | `_table` :119 | 1.14 × 0.53 × 0.72 m |
  | Chair | `_chair` :132 | — |
  | Settee | `_settee` :147 | 1.45 × 0.64 m |
  | Kitchen run: recessed sink, under-counter fridge door, 2-ring hob, range hood | `_kitchen` :232-298 | 1.53-1.60 × 0.48 m, top 0.86 m |
  | Unit bath with tub, WC with cistern, basin with mirror | `_bath` :308-359 | — |

  - Household extras come from `midori_fukumaru_household.gd:11`: kettle, dish rack, utensils, towel, soap.
  - Wood is a PBR shader (`midori_fukumaru_soft_furnishings.gd:131-151`). Boxes are bevelled (`midori_fukumaru_geometry.gd:6`) and bowls are lathed. No fake ribs.
  - Collision via `apartment_furniture_box` (`midori_fukumaru_apartments.gd:350-360`).
  - **Blocker:** it needs a `midori_near_city_handmade` host (`_kit`, `_bar`, `_looks`). That means writing an adapter that captures the meshes into `appended`, the same pattern as `map1_ramen_fitout.gd:57-69` (`JoineryHost`, `_crockery_mesh`).
- **`scripts/midori_shop_interiors.gd`** has the best generic carcass, `_cabinet` :94-124: any size, 18 mm carcass, toe-kick, framed doors, 3-drawer bay with pulls, timber shader from `midori_shop_joinery.gd:13`, bevelled (:42).
  - **Map 1 already reuses it** through the ramen fitout (`cabinet_timber` :263, `cabinet_plain` :289).
  - Also `_shelf_construction` :126, `_bowl` :209 and `_pendant` :213.
  - **This is the obvious source for kitchen cupboards, tansu, medicine cabinets and shop back-stock**, because it fits Map 1's variable-length counter slots.
- **`scripts/midori_yakitori_layout.gd`:**

  | Piece | Lines |
  |---|---|
  | Counter and stools | :8-30 |
  | Prep sink with a real void | :31-46 |
  | Grill and hood | :47-72 |
  | Dish rack | :73-81 |
  | Stock shelves | :82-88 |
  | Crockery (`_plate`, `_cup`) | reused by the ramen fitout |

  Fits a ramen shop, set-meal diner or izakaya.
- **`scripts/midori_retail_layouts.gd`:** `_shelves` :76 (lipped wall shelving), `_island` :96, `_checkout` :104 (drawers and till), rear stock cabinet :50-53. Fits a konbini, grocer or bookshop. No collision.
- **`scripts/midori_cafe_layout.gd`:**

  | Piece | Line |
  |---|---|
  | `_counter_run` | :122 |
  | `_backbar` | :135 |
  | `_grinder` | :155 |
  | `_till` | :170 |
  | `_pastry_case` | :185 |
  | `_rear_storage` | :252 |

  Plus the bentwood chair GLB.
- **`scripts/midori_upper_rooms.gd`:** `_desk` :132 (inset drawer), `_chair` :147, `_shelf` :181. `_book` adds a "BookSpineBand" strip, which is fake detail.
- **`scripts/midori_interiors.gd`:**
  - `model()` :112 fits the Polyhaven set.
  - `_furnish_home` :159 also makes a **flat box fridge and wall cabinet (:200-206) and box duvet and headboard (:222-225): bad, do not reuse.**
- **`scripts/home_base/apartment_storage_furniture.gd` / `apartment_house.gd`:**
  - GLB wrappers (above).
  - Bed, table and books are boxes (`furnishings` :232-250): bad.
  - `_sink` :375 is a SurfaceTool basin (unused).
  - `beveled` :99 is a helper.
- **Near-city shells** (`midori_near_city_konbini.gd`, `_ramen.gd`, `_koban.gd`; `_kissa.gd` has no caller) are distant display rooms with no collision.
  - Konbini goods are atlas picture cards.
  - Ramen wainscot tile joints are fake quads (:151, bad).
  - Kissa booth has fake velvet seam strips (:535, bad).
  - Only worth taking: the lathed ramen stools (`_ramen.gd:185`), stock pots (`:203`), and the konbini `_cold_wall` glass fridges (`_konbini.gd:278-298`; goods are flat atlas panels).
- **`scripts/map1/map1_house_dress.gd`** fixtures: the baseline in section 1. All flat boxes; replace all of them.

**No piece anywhere has doors or drawers that open in code.** The fridge GLB is the only one whose doors are separate nodes.

### 2c. Existing loot code to plug into
- `scripts/extraction_residential_loot.gd:18` already names surfaces: `table_top`, `under_table`, `kitchen_sink`, `kitchen_counter`, `toilet`, `bed_top`, `bedside`, `bedside_floor`, `upstairs_floor`.
- That code serves Midori south-street homes (`HOMES` :16, `SHOP_FLATS` :17), and "commercial ground floors have no eligibility" (:2-3).
- `extraction_household_loot.gd` holds the pools (tool, food, attachment) and `extraction_loot_containers.gd` the items.
- Map 1 houses only emit centre-of-room markers. A furnish step should emit markers tagged with these surface names, plus new container names.

---

## 3. Which pieces fit which room, and what loot container each offers

| Room (Map 1 use key) | Pieces to place (source) | Loot containers |
|---|---|---|
| Genkan (`layout.genkan`) | Getabako shoe cupboard (Fukumaru `_cupboard` shoe-chest size, or shop `_cabinet` 0.35 deep), umbrella stand (missing) | Shoe cupboard (small items: torch, keys) |
| Kitchen, part of `living` (`c.counters`) | Fridge GLB at the counter end; counter run (shop `_cabinet` sized to the slot, Fukumaru `_kitchen` sink and hob, or kitchenette GLB where 2.6 m fits); wall cupboards; Fukumaru household extras | **Fridge** (food, drinks), **kitchen cupboard** under the sink (tools, cans), drawers (knife, can opener), wall cupboard |
| Living / dining (`living`) | Low table or chabudai (Fukumaru `_table`), sofa (Polyhaven `Sofa_01` or Fukumaru `_settee`), TV board (Polyhaven cabinet; **TV missing**), dining table and 2 chairs (scaled Polyhaven table, Fukumaru `_chair`) | Sideboard drawers, table top, under table |
| Washitsu (`washitsu`) | Tatami (exists), oshiire (exists, needs real fusuma panels), chabudai, zabuton (missing), tansu (shop `_cabinet` drawer bay), **butsudan (missing)**, folded futon in oshiire (Fukumaru futon) | Oshiire (bedding, cases), tansu drawers |
| Bedroom (upper floor) | Bed or futon (Fukumaru `_bed`), wardrobe (Fukumaru `_cupboard`), nightstand (Polyhaven, 470 tris), desk and chair (`midori_upper_rooms._desk`), drawers GLB | **Wardrobe** (clothing), drawers, bedside, bed top |
| Bath (`bath`) | Tub (Fukumaru `_bath` tub; the current box is a stand-in), washing area with stool (missing) | — |
| Toilet (`toilet`) | Toilet GLB (clubhouse, 6k) or Fukumaru WC, small wall cabinet | Toilet tank shelf |
| Washroom (missing room type) | Basin GLB, mirror cabinet, **washing machine (missing)** | **Medicine cabinet** (bandages, meds) |
| Store (`store`) | Shelves (exists), shop `_shelf_construction` | Shelf |
| Garage / shed (carport only today; no room) | Gear bench GLB with tool case, drawers GLB, metal shelving (missing) | **Toolbox**, workbench drawers |
| Konbini / grocer (`shop`, `glass_front`) | Retail `_shelves` / `_island` / `_checkout`, konbini `_cold_wall` | Shop shelves, cold case (drinks), till |
| Café (`coffee shop`) | Café layout backbar, pastry case, espresso GLB, bentwood chairs; café 188 adapter exists | Back storage, till |
| Ramen / diner / izakaya | Ramen fitout (exists, box 185, off); yakitori counter, sink and rack | Stock shelves, cupboard |

---

## 4. Gaps

### Missing entirely, for a believable furnished Japanese home
Ordered by how much each one reads as "home":
1. **Gas hob / IH on the counter, plus range hood.** Only Fukumaru's 2-ring version and the ramen bench exist.
2. **Dining or low table, zabuton, chairs** in Map 1 (sources exist; nothing places them).
3. **TV and TV board.** No TV anywhere.
4. **Washing machine and the washroom (datsuijo/senmenjo) itself.** The `_wet` strip has bath, toilet and store only.
5. **Futon, bed and real wardrobe** in Map 1 bedrooms (sources exist).
6. **Butsudan** (family altar) in the washitsu.
7. **Kotatsu.**
8. **Medicine cabinet / mirror cabinet.** Only Fukumaru's mirror panel (:358).
9. **Microwave, rice cooker, kettle on the counter.** Fukumaru has kettle and rack only.
10. **Ceiling light fixtures.** Room lights exist as `OmniLight3D` (`map1_world.gd:770-787`) but nothing hangs there.
11. **Curtains indoors** are glow quads only; there is no rail.
12. **Shoe-off step clutter** (slippers, umbrella stand).
13. **Garage or shed contents:** metal shelving, tool chest, tyres. The house plan has no garage room; the carport is outdoors.
14. **Shop interiors for Map 1 trades.** `shop` rooms are completely empty, including glass fronts that show it.

### Existing pieces that most need improving, ranked
1. **Map 1 kitchen counter** (dress :897-934): box, steel slab and box. Replace with a `_cabinet`-based run with sink void and hob, and keep the `c.counters` contract that the café adapter and `tests/probe_cafe_counter.gd` rely on.
2. **Map 1 bedroom "wardrobe"** (dress :945-949): a single 2.3 m grey box. Replace it with a Fukumaru `_cupboard` and add a bed or futon.
3. **Map 1 bath and toilet boxes** (dress :632-633): swap in the Fukumaru tub/WC or the clubhouse toilet GLB.
4. **Oshiire** (dress :935-944): three flat boxes. Needs fusuma panels with frames and pulls, which shop joinery can produce.
5. **Shoe cupboard** (dress :888): add a door, a top and a plinth.
6. **Fridge GLB colour and style**: olive accents read military or home-base. Recolour the materials. It also needs a LOOK-cheap variant (20.7k tris).
7. **Polyhaven chair and plant triangle counts** (22k, 77k): unusable at house density without decimation.
8. **`midori_interiors._furnish_home`** box fridge and duvet (:200-225): never reuse.
9. **Map 1 shop-front vending cabinet** (dress :2039-2076): box-only and places 0 today (see section 5).

---

## 5. Vending machines and street/shop fittings (coordinator add-on)

### Map 1 already has vending machines
- **`scripts/map1/map1_prop_street.gd:206-285` `_vending()`** is the best procedural machine in the repo.
  - Size 0.98 × 1.83 × 0.70 m (size table :12).
  - The window is recessed 0.125 m with reveals. Behind it: 3 shelves of lathed cans and PET bottles with caps, price strips, a card reader, coin return and an angled take-out hatch (about y 0.36).
  - Lit window (`Kit.LIT`), 4 body colours.
- **Placed by `map1_street_life.gd`**, which is on by default (`map1_blockout.gd:156`, installed :265):
  - "vending corner" sites :908-916: 2-4 machines plus a can bin, stool and bench;
  - `_machines()` :1230-1245: 1-2 machines along walls on streets with a footway of 1.4 m or more, spaced at least 42 m apart;
  - every machine gets a glow light (:443).
- **Also placed by `map1_open_ground.gd:659`:** 2 per station square (via `Props.make` :383-389).
- The total count is generated at run time (`_counts["vending"]`, street_life :440) and needs a run to read.
- **`map1_house_dress.gd:2039-2076`** is a second, weak box-only cabinet for the rice-and-liquor and tobacco trades (:1651-1652).
  - It writes `c.vending` records (rules :764, :796) so it can be swapped for a GLB.
  - Per `docs/CLOUD_START_HERE.md:308-314` it currently places **0** (plot 4501 was refused because the road is 0.40 m from the wall; 4385 was removed by the footway guard).
- **Loot:** the `map1_prop_street` machine is the natural drinks loot spot. It already has a real take-out hatch. Use it as the interaction point (drinks: `bottled_water_closed`, `sports_bottle_closed` exist in `extraction_loot_containers.gd`).

### Machines elsewhere that are not in Map 1

| Source | Quality | Used by |
|---|---|---|
| `vending_cyberpunk.glb` + `.tscn` + `neon_vending.gd` (hologram) | Highest texture quality: full PBR, 14.8k tris. **No licence file.** Sci-fi look. Reaches 0.323 m into the protected footway at 4385 | `midori_park_props.gd:28-59`, `midori_clubhouse_cafeteria.gd:66`, `midori_street_dressing.gd:75-85` |
| `midori_near_city_lane.gd:645-666` | Medium: atlas can window, LED buttons, payment panel, recycle bin | near-city lane |
| `midori_near_city_viaduct.gd:854`, `_hotel.gd:394`, `midori_alley_life.gd:399`, `midori_street_retrofit.gd:159` | Low: boxes with printed or flat panels | various |
| `town_main.gd:7342-7357` | Poor: 5 flat boxes | old `main.tscn` |

### Other good fittings not in Map 1, worth reusing

| Fitting | Source | Quality / use |
|---|---|---|
| Capsule toy machine (gacha) | `midori_near_city_arcade.gd:3598-3616` `_gacha` | Real clear case, 11 capsules, dial. Good; pairs with vending corners |
| Prize crane | `midori_near_city_zakkyo.gd:448-469` | Lit case, lathed plush toys. Good |
| Konbini glass drink fridges | `midori_near_city_konbini.gd:278-298` `_cold_wall` | Medium; goods are flat atlas panels. Indoor drinks loot |
| Florist cooler | `midori_near_city_flower.gd:459-493` | Good, but holds flowers, not drinks |
| `market_stall_lod0.glb` | `assets/shinrai/streets/midori_market_stall/` | 36k tris, `PROVENANCE.json`. Used in south street and home base |
| `ac_condenser.glb`, `shop_lantern.glb` | `assets/shinrai/streets/midori_facade/` | Original, `PROVENANCE.json`. Used in home base and south street |
| `recycling_cyberpunk.glb` | parks | PBR; same licence question |

Not found anywhere as a builder: ATM, phone booth, cigarette machine, ice-cream freezer.

---

## Suggested order (labelled default, not decided)
1. Write a `map1_house_furnish.gd` pass after `Dress.dress` (rules :779), with an `appended` channel plus container-tagged loot markers.
2. Kitchen first: `_cabinet` run with sink and hob, plus the recoloured fridge GLB. This is the highest loot value.
3. Bedrooms (futon or bed, wardrobe), washitsu (chabudai, tansu, butsudan), then the wet strip.
4. Shop rooms for the glass-front trades: retail shelves and cold wall.
5. Measure LOOK triangle cost per house before and after: about 520 LOOK houses within 250 m.
