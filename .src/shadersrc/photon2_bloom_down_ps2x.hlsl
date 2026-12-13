// Photon 2 shader bloom: 13-tap downsample, one mip level.
//
// $basetexture = the source level (rtCapture for level 1, down[i-1] after that).
// Each tap lands on a texel corner, so bilinear filtering averages four texels per tap.
//
// Constants:
//   c0.xy  source texel size (1 / width, 1 / height)
//   c0.zw  destination size in pixels
//   c1.x   half-pixel UV correction (0 or 1)
//   c1.y   linearise (1 on the first level only: squares each tap, gamma 2.0)

#include "photon2_bloom_common.hlsl"

#define SourceTexel Constants0.xy
#define DestSize    Constants0.zw
#define UVFix       Constants1.x
#define Linearise   Constants1.y

float3 Tap( float2 uv )
{
	float3 c = tex2D( TexBase, uv ).rgb;
	return lerp( c, c * c, Linearise );
}

float4 main( PS_INPUT i ) : COLOR
{
	float2 uv = FixUV( i.uv, DestSize, UVFix );
	float2 t = SourceTexel;

	// Centre: 0.125
	float3 sum = Tap( uv ) * 0.125;

	// ( +-1, +-1 ): 0.125 each
	sum += ( Tap( uv + t * float2( -1.0, -1.0 ) )
		   + Tap( uv + t * float2(  1.0, -1.0 ) )
		   + Tap( uv + t * float2( -1.0,  1.0 ) )
		   + Tap( uv + t * float2(  1.0,  1.0 ) ) ) * 0.125;

	// ( +-2, 0 ) and ( 0, +-2 ): 0.0625 each
	sum += ( Tap( uv + t * float2( -2.0,  0.0 ) )
		   + Tap( uv + t * float2(  2.0,  0.0 ) )
		   + Tap( uv + t * float2(  0.0, -2.0 ) )
		   + Tap( uv + t * float2(  0.0,  2.0 ) ) ) * 0.0625;

	// ( +-2, +-2 ): 0.03125 each
	sum += ( Tap( uv + t * float2( -2.0, -2.0 ) )
		   + Tap( uv + t * float2(  2.0, -2.0 ) )
		   + Tap( uv + t * float2( -2.0,  2.0 ) )
		   + Tap( uv + t * float2(  2.0,  2.0 ) ) ) * 0.03125;

	return float4( sum, 1.0 );
}
