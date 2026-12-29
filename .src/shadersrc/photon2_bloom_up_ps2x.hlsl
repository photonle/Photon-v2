// Photon 2 shader bloom: upsample one mip level.
//
//   up[i] = ( down[i] + spread3 * tent9( up[i+1] ) ) * outScale
//
// The add happens here with two textures, so no blend state is involved.
//
// Fringe: spread3 gives each colour channel its own weight for the wider level, so one
// channel reaches further than the others and tints the wide part of the glow. outScale is
// 1 1 1 on every level except level 1, where it can rescale each channel so its total
// weight matches the scalar spread's (see applyTunables in cl_render_bloom_shader.lua).
// With ph2_bloom_shader_fringe 0, spread3 is the scalar spread on all three channels and
// outScale is 1 1 1.
//
// $basetexture = up[i+1] (the smaller level; down[N] when i + 1 = N)
// $texture1    = down[i] (same size as the destination)
//
// Constants:
//   c0.xy  $basetexture texel size (1 / width, 1 / height)
//   c0.zw  destination size in pixels
//   c1.x   half-pixel UV correction (0 or 1)
//   c1.y   tent radius, in $basetexture texels
//   c2.xyz per-channel spread (weight of the wider level)
//   c3.xyz per-channel output scale

#include "photon2_bloom_common.hlsl"

#define BaseTexel Constants0.xy
#define DestSize  Constants0.zw
#define UVFix     Constants1.x
#define Radius    Constants1.y
#define Spread3   Constants2.xyz
#define OutScale  Constants3.xyz

float4 main( PS_INPUT i ) : COLOR
{
	float2 uv = FixUV( i.uv, DestSize, UVFix );
	float2 t = BaseTexel * Radius;

	// 3x3 tent: centre 4, edges 2, corners 1, all divided by 16.
	float3 tent = tex2D( TexBase, uv ).rgb * 4.0;

	tent += ( tex2D( TexBase, uv + float2( -t.x,  0.0 ) ).rgb
			+ tex2D( TexBase, uv + float2(  t.x,  0.0 ) ).rgb
			+ tex2D( TexBase, uv + float2(  0.0, -t.y ) ).rgb
			+ tex2D( TexBase, uv + float2(  0.0,  t.y ) ).rgb ) * 2.0;

	tent += ( tex2D( TexBase, uv + float2( -t.x, -t.y ) ).rgb
			+ tex2D( TexBase, uv + float2(  t.x, -t.y ) ).rgb
			+ tex2D( TexBase, uv + float2( -t.x,  t.y ) ).rgb
			+ tex2D( TexBase, uv + float2(  t.x,  t.y ) ).rgb );

	tent *= ( 1.0 / 16.0 );

	float3 sameLevel = tex2D( Tex1, uv ).rgb;

	return float4( ( sameLevel + Spread3 * tent ) * OutScale, 1.0 );
}
