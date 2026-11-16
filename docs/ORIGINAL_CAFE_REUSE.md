# Original Mori craft in Map1

Coffee shop188 can reuse Shinrai's original espresso machine and one individual
pastry on its existing interior counter. The old complete café layout and pastry
case are excluded. No other café receives these props.

`Map1Blockout.original_cafe_craft` controls new FULL-house promotions. It is
currently false while Claude resolves the final enablement wording in his chat.
The enabled installation has already been tested and rendered; do not confuse
that saved checkpoint with the current disabled default. Codex received an `ok`
after showing the exact design, and recorded the original messages in staging
`collaboration/cafe_approval_chat_evidence.json`. No further Codex question is
pending. The two chats are coordinating that input difference.

World calls `map1_original_cafe_craft.gd.install(house, site, true)` once, before
adding a visible house, only for188 with visuals and the map flag enabled. Off
skips the module and assets. `OriginalCafeCraft` is an ordinary child of that
house, containing `OriginalEspresso` and `OriginalPastry`; native demotion frees
the subtree. Changing the flag affects subsequent promotions, rather than
removing objects in view.

The adapter derives its plot-space poses from the actual ground-floor counter's
worktop, wall direction and top. The top already includes the floor datum.
Authored scale and materials remain intact; the original helper enables the
pastry's linear vertex colours on an instance material. No new collision or
lights are created. GLB, import-settings, helper and native-plan hashes bind the
independently measured fit. A changed input is refused for review rather than
silently assuming the old clearance result still applies. These source-file
guards were verified in the authoring checkout; packed export behaviour has not
been tested.

Validated on16 November2026:

- Native counter fit passed at two source checkpoints with the same exact plan
  and poses: full support, overhead space, other fixtures, partitions, native
  door/route/window/low guards and conservative door-motion envelopes.
- Direct adapter lifecycle:148 checks passed,0 failed, exit0 and empty stderr.
  Covers lazy off, exact poses/materials, refusals, idempotence and node cleanup.
- Real World lifecycle:98 passed,0 failed, exit0 and empty stderr. Controlled
  native promotion/demotion/BOX revisit, unrelated shop185 and visuals-off pass.
- Ordinary World promotion at the approved camera, with the production default
  true and no fixture flag assignment/manual installation: capture completed
  with0 fixture errors and485 unchanged source pins. The actual house owns the
  exact approved pair. Independent visual review agrees with the staged design.
  The renderer reported seven Texture RIDs at shutdown; this is retained as a
  capture-cleanup warning, not diagnosed as a gameplay leak.

Evidence is in the separate staging checkout
`C:/Users/hp/OneDrive/Documenti/ChatGPT/shinrai/collaboration/`:
`original_cafe_adapter_lifecycle_v1.json`,
`original_cafe_world_lifecycle_v1.json`,
`original_cafe188_installed_v1/original_cafe188_installed_capture.json`, and
`original_cafe188_installed_review.md`. The installed PNG is in that capture
folder. This is installation and focused lifecycle proof, not an owner walk,
performance benchmark or packed release acceptance.

Root owns the adapter and independent QA. Claude owns the general World,
Blockout, counter descriptors and dressing. The single caller was jointly
reconciled. An earlier crossed implementation is preserved in staging; keep the
tested805C adapter and one caller rather than reintroducing a duplicate.
