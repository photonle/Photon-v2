// Photon 2 shader bloom: final composite. One opaque full-screen pass on the scene
// render target that restores the scene and adds the bloom in the same draw.
//
//   out = scene + encode( shoulder( up[1] * intensity ) + meshSource_linear * sourceGain )
//
// encode is sqrt (back to gamma space). shoulder(x) = 1 - exp( -x * k ), blended
// against plain x by the shoulder amount. Scene alpha passes through.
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

#include "photon2_bloom_common.hlsl"

#define Intensity  Constants0.x
#define SourceGain Constants0.y
#define Shoulder   Constants0.z
#define ShoulderK  Constants0.w
#define DestSize   Constants1.xy
#define UVFix      Constants1.z

float4 main( PS_INPUT i ) : COLOR
{
	float2 uv = FixUV( i.uv, DestSize, UVFix );

	float4 scene = tex2D( TexBase, uv );
	float3 bloom = tex2D( Tex1, uv ).rgb * Intensity;
	float3 meshSource = tex2D( Tex2, uv ).rgb;

	float3 shaped = lerp( bloom, 1.0 - exp( -bloom * ShoulderK ), Shoulder );
	float3 light = shaped + meshSource * meshSource * SourceGain;

	return float4( scene.rgb + sqrt( max( light, 0.0 ) ), scene.a );
}
