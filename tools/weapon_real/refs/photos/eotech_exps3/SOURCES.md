# EOTech HWS EXPS3 (key: eotech_exps3) - reference sources

Measurement only. Nothing here ships in the game. Fetched 2026-12-16 with User-Agent `ShinraiRefBot/1.0`.

Product page: https://www.eotechinc.com/products/eotech-hws-exps3 (image list read from the store's public product JSON, https://www.eotechinc.com/products/eotech-hws-exps3.json)
Image base URL: `https://cdn.shopify.com/s/files/1/0698/3044/3191/files/` (EOTech's own Shopify CDN; 700x700 is the largest size served for the black set)

Scale method: bounding box of the opaque pixels (transparent PNG) / published length 96.5 mm (3.8 in). Check: the height then reads 74.6 mm against 73.7 mm published (1.2 % off), so the side views are close to orthographic.

| File | Direct URL | Author / licence | View | Pixels | Scale |
|---|---|---|---|---|---|
| eotech_exps3_ls.png | base + `exps3_ls.png` | EOTech product photo (all rights reserved; measuring only) | LEFT side profile, front to the left: hood, laser label, NV button, up/down buttons, QD lever, CR123 cap (closed, at front) | 700x700 | 521 px long -> 5.40 px/mm (scale from 96.5 mm length); height 403 px = 74.6 mm |
| eotech_exps3_clear_ls_2048.png | base + `HWS_EXPS3_Clear_LS.webp` (served as PNG) | EOTech product photo | LEFT side profile, "Clear anodized" (champagne) finish, same geometry, highest resolution available | 2048x2048 | 1692 px long -> 17.53 px/mm; height 1283 px = 73.2 mm (checks against 73.7 mm) |
| eotech_exps3_rs.png | base + `exps3_rs.png` | EOTech product photo | RIGHT side profile: windage/elevation turrets (DOWN, RIGHT), cross-bolt, battery cap swung OPEN on its lanyard at the right | 700x700 | 571 px incl. the open cap: do not use the bbox for length; use 5.40 px/mm only if you re-measure the body |
| eotech_exps3_to.png | base + `exps3_to.png` | EOTech product photo | TOP view (hood, window from above, base) | 700x700 | 529 px incl. cap; perspective small |
| eotech_exps3_f.png | base + `exps3_f.png` | EOTech product photo | FRONT view (window, battery cap end) | 700x700 | 336 px wide incl. cap knob; width 58.4 mm published |
| eotech_exps3_br.png | base + `exps3_br.png` | EOTech product photo | REAR view (window, rear plate with E logo, two screws, cross-bolt nuts) | 700x700 | 319 px wide |
| eotech_exps3_flo.png, _fro.png, _rlo.png, _rro.png | base + `exps3_flo.png` etc. | EOTech product photos | 3/4 views front-left, front-right, rear-left, rear-right | 700x700 each | perspective, no scale |
| reticle_eotech_68moa_ring_1dot_thumb.png | base + `reticle_0_2x_b587b041-aff0-4b91-a5be-2fa4302cdf29.png` | EOTech | RETICLE thumbnail: 68 MOA ring + 1 MOA dot (EXPS3-0) | 110x77 | n/a |
| reticle_eotech_68moa_ring_2dot_thumb.png | base + `reticle_2_2x_1.png` | EOTech | RETICLE thumbnail: 68 MOA ring + two 1 MOA dots (EXPS3-2) | 110x77 | n/a |
| commons_EOTech_HWS_reticle.png | https://upload.wikimedia.org/wikipedia/commons/2/2b/EOTech_HWS_reticle.png. Page: https://commons.wikimedia.org/wiki/File:EOTech_HWS_reticle.png | Andy Sou, CC BY-SA 4.0, 2020-02-24 | RETICLE diagrams of eight HWS patterns (-0, -0GRN, -2, -300, -4, XR308, FN303, SAGE), labels in Chinese; ring with four outward ticks | 1982x1042 | n/a |
| eotech_exps3hd_spec_sheet_opticsplanet.pdf | https://www.opticsplanet.com/i/pdf/opplanet-eotech-hws-1x1-2-85in-holographic-red-dot-sight-68-moa-ring-1-moa-dot-black-exps3hd-ss.pdf | EOTech sell sheet (dealer copy) for the newer EXPS3 HD (hoodless) - NOT the same housing; kept for the reticle/spec wording only | PDF | n/a |
| eotech_full_catalog.pdf | https://cdn.shopify.com/s/files/1/0698/3044/3191/files/EOTECH_Full_Catalog.pdf (linked from the product page) | EOTech catalog | Whole-range catalog (16.5 MB). Pages not inspected here (no PDF page renderer on this machine); look for the EXPS3 page | PDF | n/a |

Not found: a manufacturer drawing with the window size and the optical-axis height; EOTech's page states only "7 mm raised base for lower 1/3 co-witness". Retailer pages (blocked to scripts) quote a window of about 1.20 x 0.85 in.
