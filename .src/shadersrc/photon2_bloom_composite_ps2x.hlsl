// Photon 2 shader bloom: final composite. One opaque full-screen pass on the scene
// render target that restores the scene and adds the bloom in the same draw.
//
//   x    = up[1] * intensity
//   y    = x + spill( x )
//   out  = scene * sceneGain + encode( shoulder( y ) + meshSource_linear * sourceGain )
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

#include "photon2_bloom_common.hlsl"

#define Intensity  Constants0.x
#define SourceGain Constants0.y
#define Shoulder   Constants0.z
#define ShoulderK  Constants0.w
#define DestSize   Constants1.xy
#define UVFix      Constants1.z
#define SceneGain  Constants1.w
#define RtoG       Constants2.x
#define RtoB       Constants2.y
#define GtoR       Constants2.z
#define GtoB       Constants2.w
#define BtoR       Constants3.x
#define BtoG       Constants3.y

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

	float3 light = shaped + meshSource * meshSource * SourceGain;

	return float4( scene.rgb * SceneGain + sqrt( max( light, 0.0 ) ), scene.a );
}
