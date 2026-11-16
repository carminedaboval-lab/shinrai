# Local asphalt footway — installed bounded trial

The circle and its two approach footways now use restrained grain from the
existing SHINRAI road aggregate texture, following the approved street reference.
Codex owns the new shader/material; Claude added default-off retained colour
in both existing emitters and the guarded three-carrier assignment.

The shader retains actual packed FOOTWAY RGB, roughness .92, and uses world-XZ
metres at a 2 m repeat. It writes no opacity, alpha marker or displacement.
Clamping makes its full-resolution input response average about .95866;
this is not an exact mean-preserving brightness operation.

Checkpoint: Blockout `7fa0bad8…`, Street `23bcf1a3…`, shader `558bd2a5…`,
material `af66f8a0…`; full hashes are in the expected manifest/comparison.

All three arms exited 0, empty stderr, with three matched views each. All526
input pins matched and stayed unchanged. Exact oriented position, winding,
normal and RGBA triangle unions passed, with exact collisions and other meshes
including CircleAsphalt. Moving top faces adds three meshes/surfaces/descendants,
zero total triangles or physics. All188 unselected light binding records match.
Native metre UVs remain valid; grain uses world projection across the joins.

The isolated strength-zero render was pixel-exact. Native strength-zero views
differ at only five pixels over three1920x1080 frames, each by one8-bit channel
level; none differs more. Codex viewed both joins and the close gutter and
accepts the subtle continuous grain. Claude's independent visual confirmation
is recorded on the shared board; joint appearance closure awaits that reply.

The original uninstrumented world suite passed **83/83**, exit0. Earlier
instrumented runs had timing failures; this single native control does not
erase those records or establish general FPS improvement. Full geometry checks
cover only these three carriers; no whole-map traversal/clearance claim.

Source hold released. Final images/reports: `docs/qa/local_footway_20261116/`.
Raw manifests and the frozen protocol remain in the collaboration workspace.
