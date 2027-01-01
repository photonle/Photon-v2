// Photon 2 shader bloom: final composite. One opaque full-screen pass on the scene
// render target that restores the scene and adds the bloom in the same draw.
//
//   x     = up[1] * intensity
//   y     = x + spill( x )
//   sharp = burn( meshSource_linear )
//   out   = scene * sceneGain + encode( shoulder( y ) + sharp * sourceGain )
//
// encode is sqrt (back to gamma space). shoulder(x) = 1 - exp( -x * k ), blended
// against plain x by the shoulder amount. Scene alpha passes through.
//
// Spill (Color Bleed): what the shoulder takes off a channel is that channel's excess.
// Each channel receives a share of the excess a brighter channel has over its own, so the
// hue shifts where the bloom overexposes (near a light's centre) and the dim edge of the
// glow keeps its colour. Equal channels exchange nothing, so white and grey stay neutral.
// The six weights arrive already multiplied by ph2_bloom_shader_spill. With all six at 0,
// y = x and this is the plain shoulder. The sharp mesh term is not spilled: it is 8-bit
// and has no excess to move.
//
// Burn (Highlight Burn): the blurred bloom carries no detail, and where it overexposes it
// fills the channels a light's own texture shows its detail in. So the sharp mesh term
// burns out instead: above a brightness threshold each channel is lifted toward the
// brighter ones, and the detail reads against the coloured glow.
//   burn   = saturate( ( peak - threshold ) * strength ) * over
//   target = per channel, the largest of its own value and each other channel's value
//            times that pair's burn weight
//   sharp  = lerp( meshSource_linear, target, burn )
// peak is the sharp term's brightest channel in gamma space (as the texture is drawn).
// over is how much the shoulder takes off the bloom at this pixel, capped at 1, so a
// light whose glow does not overexpose keeps its authored colours, and like the spill
// this does nothing with the shoulder at 0. With the strength at 0 the sharp term is
// unchanged.
// The six burn weights set the colour a light burns to. All at 1, every channel reaches
// the brightest one: white. With red to blue at 0, red lifts green only: yellow. A lift
// never lowers a channel, so nothing gets darker and white stays white.
//
// $basetexture = rtStore      (the scene before the emitters were captured, gamma space)
// $texture1    = up[1]        (linear)
// $texture2    = rtMeshSource (8-bit, gamma space, mesh lights on black, copied before
//                              the bloom draws paint over them)
//
// Constants:
//   c0.x   intensity, already divided by the sum of spread^k
//   c0.y   gain on the sharp mesh source
//   c0.z   shoulder amount (0 = linear, 1 = full soft clip)
//   c0.w   shoulder k
//   c1.xy  destination size in pixels
//   c1.z   half-pixel UV correction (0 or 1)
//   c1.w   scene gain (1 normally, 0 for debug view 4: the light alone, on black)
//   c2     spill weights: red to green, red to blue, green to red, green to blue
//   c3.xy  spill weights: blue to red, blue to green
//   c3.z   burn strength (0 = off)
//   c3.w   burn threshold (gamma space, 0 to 1)
//   c11.xy burn weights: red to green, red to blue
//   c12.xy burn weights: green to red, green to blue
//   c13.xy burn weights: blue to red, blue to green
//
// c0 to c3 are all in use, so the burn weights come in through $viewprojmat, which
// screenspace_general passes to the pixel shader one matrix row per register from c11.

#include "photon2_bloom_common.hlsl"

#define Intensity     Constants0.x
#define SourceGain    Constants0.y
#define Shoulder      Constants0.z
#define ShoulderK     Constants0.w
#define DestSize      Constants1.xy
#define UVFix         Constants1.z
#define SceneGain     Constants1.w
#define RtoG          Constants2.x
#define RtoB          Constants2.y
#define GtoR          Constants2.z
#define GtoB          Constants2.w
#define BtoR          Constants3.x
#define BtoG          Constants3.y
#define BurnStrength  Constants3.z
#define BurnThreshold Constants3.w

// Rows 1 to 3 of $viewprojmat.
const float4 BurnFromRed   : register( c11 );
const float4 BurnFromGreen : register( c12 );
const float4 BurnFromBlue  : register( c13 );

#define BurnRtoG      BurnFromRed.x
#define BurnRtoB      BurnFromRed.y
#define BurnGtoR      BurnFromGreen.x
#define BurnGtoB      BurnFromGreen.y
#define BurnBtoR      BurnFromBlue.x
#define BurnBtoG      BurnFromBlue.y

float4 main( PS_INPUT i ) : COLOR
{
	float2 uv = FixUV( i.uv, DestSize, UVFix );

	float4 scene = tex2D( TexBase, uv );
	float3 x = tex2D( Tex1, uv ).rgb * Intensity;
	float3 meshSource = tex2D( Tex2, uv ).rgb;

	// What the soft clip takes off each channel. Zero when the shoulder is linear,
	// about x^2 / 2 for a dim value, so the edge of a glow keeps its colour.
	float3 lost = x - lerp( x, 1.0 - exp( -x * ShoulderK ), Shoulder );

	// A channel receives only the excess a brighter channel has over its own.
	// Equal channels (white, grey) exchange nothing, so neutral light stays neutral.
	float3 spill;
	spill.r = max( lost.g - lost.r, 0.0 ) * GtoR + max( lost.b - lost.r, 0.0 ) * BtoR;
	spill.g = max( lost.r - lost.g, 0.0 ) * RtoG + max( lost.b - lost.g, 0.0 ) * BtoG;
	spill.b = max( lost.r - lost.b, 0.0 ) * RtoB + max( lost.g - lost.b, 0.0 ) * GtoB;

	float3 y = x + spill;
	float3 shaped = lerp( y, 1.0 - exp( -y * ShoulderK ), Shoulder );

	// The sharp term's bright detail burns out where the bloom overexposes. Each channel
	// is lifted toward the brighter ones by that pair's weight, so nothing gets darker.
	float3 sharp = meshSource * meshSource;
	float peak = max( meshSource.r, max( meshSource.g, meshSource.b ) );
	float over = saturate( max( lost.r, max( lost.g, lost.b ) ) );
	float burn = saturate( ( peak - BurnThreshold ) * BurnStrength ) * over;

	float3 burnTarget;
	burnTarget.r = max( sharp.r, max( sharp.g * BurnGtoR, sharp.b * BurnBtoR ) );
	burnTarget.g = max( sharp.g, max( sharp.r * BurnRtoG, sharp.b * BurnBtoG ) );
	burnTarget.b = max( sharp.b, max( sharp.r * BurnRtoB, sharp.g * BurnGtoB ) );
	sharp = lerp( sharp, burnTarget, burn );

	float3 light = shaped + sharp * SourceGain;

	return float4( scene.rgb * SceneGain + sqrt( max( light, 0.0 ) ), scene.a );
}
