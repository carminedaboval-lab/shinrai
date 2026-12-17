# Glock 17 Gen 5 MOS: reference sources (measurement only, not shipped)

Fetched 2026-12-16 with User-Agent `ShinraiRefBot/1.0`.

Existing reference (not re-downloaded, not on disk): Commons "Glock 17 Gen 5 Gun white bg crop.png" (8124x5200, left side, 8.8 px/mm, CC BY 2.0 Tony Webster). It stays the best LEFT side. What was missing was a true RIGHT side, a front and rear view; this folder adds those.

## Manufacturer 360-degree player frames (GLOCK Ges.m.b.H.)
- Page: https://eu.glock.com/en/products/pistols/g17-gen5-mos (product "G17 Gen5 MOS FS", page marks it discontinued)
- Player: object2vr, image path `https://eu.glock.com/3DPlayer/g17_gen5_mos_fs/`, 24 columns x 5 rows (15 degree steps), level 0 = 1512x1008 in 2x2 tiles of 756 px with 1 px overlap. Tile URL pattern `c{N}_l0_{y}_{x}.jpg` (N = column + 24 x row). Each file below is the four level-0 tiles stitched losslessly (1 px border trimmed per tile) and saved as PNG.
- Author / rights: GLOCK Ges.m.b.H. product photography, all rights reserved; used for measurement only.
- Camera: studio turntable, white background, row 0 is close to level. Not a render.

| File | Direct URLs | View | Pixels | Scale |
|---|---|---|---|---|
| glock_mfr_3d_c06_left_side.png | .../c6_l0_{0,1}_{0,1}.jpg | LEFT side, square-on (markings "17 Gen5 AUSTRIA 9x19" visible) | 1512x1008 | pistol spans 703 px; OAL 202 mm gives **3.48 px/mm**. Check: height 483 px / 3.48 = 138.8 mm against the published 139 mm, so the view is close to orthographic |
| glock_mfr_3d_c18_right_side.png | .../c18_l0_{0,1}_{0,1}.jpg | RIGHT side, square-on | 1512x1008 | 701 px / 202 mm = **3.47 px/mm**; height 483 px gives the same check |
| glock_mfr_3d_c00_rear.png | .../c0_l0_... | rear view (muzzle away) | 1512x1008 | 133 px wide. In perspective: the near (rear) end is magnified, so 133 px / 3.48 = 38 mm reads more than the published 34 mm overall width. Use it for shape, not size |
| glock_mfr_3d_c12_front.png | .../c12_l0_... | front view (muzzle toward camera) | 1512x1008 | 112 px wide; same perspective note |
| glock_mfr_3d_c96_top_rear_oblique.png | .../c96_l0_... | row 4, high oblique from behind and above (not a true top view) | 1512x1008 | foreshortened, no scale |

Lower resolution than the existing Commons left (3.5 against 8.8 px/mm), but these are the only clean right, front and rear views, and both sides come from one rig.

## Found but not downloaded (Wikimedia upload server returned HTTP 429 for the whole session)
- Commons "Glock 17 Gen 5 Handgun (52842535866).jpg", 9366x6209, CC BY 2.0, Tony Webster, 2023-02-25. LEFT-side macro close-up of the slide markings, slide stop, takedown lever, mag catch and grip texture.
  Page https://commons.wikimedia.org/wiki/File:Glock_17_Gen_5_Handgun_(52842535866).jpg ; file https://upload.wikimedia.org/wikipedia/commons/3/30/Glock_17_Gen_5_Handgun_%2852842535866%29.jpg
