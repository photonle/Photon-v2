// Photon 2 shader bloom: debug view. Shows one texture full-screen, opaque.
// Selected with ph2_bloom_shader_debug.
//
// $basetexture = the texture to view
//
// Constants:
//   c0.x   gain
//   c0.y   apply sqrt (1 for linear chain textures, 0 for the gamma-space capture)
//   c0.zw  destination size in pixels
//   c1.x   half-pixel UV correction (0 or 1)

#include "photon2_bloom_common.hlsl"

#define Gain     Constants0.x
#define UseSqrt  Constants0.y
#define DestSize Constants0.zw
#define UVFix    Constants1.x

float4 main( PS_INPUT i ) : COLOR
{
	float2 uv = FixUV( i.uv, DestSize, UVFix );

	float3 c = max( tex2D( TexBase, uv ).rgb * Gain, 0.0 );
	c = lerp( c, sqrt( c ), UseSqrt );

	return float4( c, 1.0 );
}
