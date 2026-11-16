# Original Midori trees reused in Map1

The original assets were present but Map1's tree generator did not load them.
The owner redirected work from custom placeholder refinement to asset reuse.

Installed adapter: `scripts/map1/map1_original_street_trees.gd` (2857d4e7…);
the initial Blockout hookup was ab74c769. The actual v2 capture pins Blockout
7a2b9c40. Later peer collider changes are outside that whole-source checkpoint.
Existing `Medium011` and `Medium010`
models come from the Realistic Trees Collection already used by Midori's street
and corporate planting. The existing prototype/material adapter is reused.
Authored meshes, UVs, textures, alpha cutout, imported LODs and shadow meshes
remain shared; no new tree artwork or replacement mesh was generated.

First scope: **24 existing shop-row tree anchors**, in 22 spatial batches using
the existing 32 m cell transform packer. Source base geometry totals 191,344
triangles before visibility/LOD selection; this is not a per-frame/FPS claim.
Only these 24 native placeholder instances are collapsed. The 9,752 others retain
their previous trunk/crown poses. The reuse adapter adds no collision bodies;
Claude's later citywide trunk-collision feature is a separate change.

Actual referenced geometry supplies uniform tree height and bark-root seating.
The original general AABB placement was measured70–78mm above the actual bark
base for these tilted imports. The adapter preserves the source geometry and
seats its seven-vertex authored bark base at the existing ground anchor.

Native Vulkan integration evidence: **29,749 assertions passed, 0 failed**,
empty stderr, normal completion and 901 unchanged input pins. Checks include
fallback suppression/preservation, source resources/materials, UVs/LODs,
normalization, root seating, cell coverage and absence of added collisions.

Codex viewed the actual shop-row PNG: the original textured trees are visible.
The camera uses the unchanged native shop-row computation and lighting.
The first minimized-window JPEG was too dark and is not visual evidence;
v2 captures the same scene through an always-active offscreen viewport.

Accepted evidence snapshot: `original_tree_reuse_capture_v2/`. This proves the
first reuse section, not conversion of every city tree or all original-map art.
Broader candidates are inventoried in `original_map_street_reuse_inventory.md`.
Claude's independent review is requested on the visible discussion board.
