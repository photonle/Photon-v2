// Shared helpers for the Photon 2 shader bloom passes (cl_render_bloom_shader.lua).
//
// Every material sets $linearread_* and $linearwrite to 1, so the engine does no
// sRGB conversion on read or write. All gamma handling is explicit in these shaders:
// the 8-bit capture is squared once on the first downsample (gamma 2.0 approximation)
// and the composite takes the square root on the way back out.

#include "common.hlsl"

// Half-pixel correction.
//
// Assumes render.DrawScreenQuad interpolates UVs from 0.5/size at the first
// destination pixel centre to (size-0.5)/size one full target-width further on
// (Direct3D 9 half-pixel convention). That samples up to one texel off at the far
// corner. The remap below puts destination pixel k at (k + 0.5) / size.
//
// Not verified in GMod, so it is switched by UV_FIX in cl_render_bloom_shader.lua
// (enabled = 0 or 1). It is currently off.
float2 FixUV( float2 uv, float2 destSize, float enabled )
{
	float2 halfTexel = 0.5 / destSize;
	float2 fixedUV = ( uv - halfTexel ) * ( destSize / ( destSize - 1.0 ) ) + halfTexel;
	return lerp( uv, fixedUV, enabled );
}
