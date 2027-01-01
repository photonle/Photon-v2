// Whelen Liberty (48")
// Model: Tyler Designs, Roegen, Schmal.
//
// Source recovered from the shipped model with ../decompile_mdl.py (the
// round trip compiles back to matching geometry; see ../compare_mdl.py).
// Build with ../build_models.bat.
//
// Bodygroups are only ever appended, and options within a bodygroup are only
// appended, so indices used by existing components and vehicles stay valid.
// New geometry is weighted to existing bones: studiomdl orders bones by first
// use, so a new bone would shift the index of every bone after it.
//
// Additions after the original:
//   front_inner 5 / rear_inner 2: "center" - a single module centered on the
//     bar with a takedown pod on each side (as on Bellingham, WA PD's bars).
//     Pair it with the "thirds" frame on the same face.
//   front_frame / rear_frame: the extrusion sections on each face.
//     0 = two 24" sections joined at the center (the original look)
//     1 = three 16" sections joined either side of the inner modules
//   alpr: license plate reader cameras (0 = none, 1 = shown). A mounting
//     plate runs fore-aft between the bar and each foot, bends up just
//     outside the bar's faces, and carries a camera at each end: the front
//     ones aim forward and 25 degrees out, the rear ones straight out to the
//     side (as on Bellingham, WA PD's bars). Each side is weighted to its foot
//     bone so it follows the feet. The cameras and plates come from Paolo /
//     CEFR's LAPD ALPR prop, scaled 1.6x, without its roof support pins;
//     materials are alpr*.vmt.

$modelname "schmal/whelen_liberty_48.mdl"

$bodygroup "whelen_liberty_48"
{
	studio "whelen_liberty_48.smd"
}

$bodygroup "front_inner"
{
	studio "linear_f3.smd"
	studio "takedown3_f3.smd"
	studio "takedown32_f3.smd"
	studio "takedown62_f3.smd"
	studio "spacer_f3.smd"
	studio "center_f3.smd"
}

$bodygroup "front_middle"
{
	studio "linear_f2.smd"
	studio "takedown3_f2.smd"
	studio "takedown32_f2.smd"
	studio "takedown62_f2.smd"
	studio "spacer_f2.smd"
}

$bodygroup "front_outer"
{
	studio "linear_f1.smd"
	studio "takedown3_f1.smd"
	studio "takedown32_f1.smd"
	studio "takedown62_f1.smd"
	studio "spacer_f1.smd"
}

$bodygroup "rear_inner"
{
	studio "linear_r3.smd"
	studio "spacer_r3.smd"
	studio "center_r3.smd"
}

$bodygroup "rear_middle"
{
	studio "linear_r2.smd"
	studio "spacer_r2.smd"
}

$bodygroup "rear_outer"
{
	studio "linear_r1.smd"
	studio "spacer_r1.smd"
}

$bodygroup "feet"
{
	studio "foot_l.smd"
	blank
}

$bodygroup "straps"
{
	studio "strap_l.smd"
	blank
}

$bodygroup "front_frame"
{
	studio "frame_halves_f.smd"
	studio "frame_thirds_f.smd"
}

$bodygroup "rear_frame"
{
	studio "frame_halves_r.smd"
	studio "frame_thirds_r.smd"
}

$bodygroup "alpr"
{
	blank
	studio "alpr.smd"
}

$surfaceprop "default"
$mostlyopaque

// Where the model samples lighting. studiomdl would otherwise center it on the
// bounds, which the ALPR cameras push forward; pinned to the original bar's.
$illumposition 0 0 -0.988877

$cdmaterials "schmal/photon/whelen_liberty/"

$sequence "idle" "idle.smd" activity ACT_IDLE -1 fps 30 loop

$collisionmodel "collision.smd"
{
	$mass 1.0
}
