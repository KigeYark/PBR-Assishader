#version 460 core
#define DEFERRED_SHADER
#define AO_COMPUTE
#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"
#ifdef NEED_SPRITE_BOUNDS
#include "/libs/AtlasAO.glsl"
layout(local_size_x=16,local_size_y=16) in;
const vec2 workGroupsRender = vec2(1.0,1.0);
void main() {
#if TXAO != 4
    if (!showAlbedoPreview()) return;
#endif
    ivec2 p = ivec2(gl_GlobalInvocationID.xy);
    if (any(greaterThanEqual(p,ivec2(screenSize))) || texelFetch(depthtex0,p,0).r>=1.0) return;
    vec2 uv = texelFetch(colortex3,p,0).xy;
    if (uv.x==-1.0) return;
    ivec2 cell = ivec2(abs(uv)*vec2(textureSize(colortex5,0)));
    ivec2 slot = addressFor(cell);
#ifdef AO_ATLAS
    // Cumulative high bits encode the maximum level, never the sum.
    // An OR also claims the slot. Publishing the ticket cannot erase
    // a larger footprint submitted by another surface during allocation.
    uvec2 flags = floatBitsToUint(uv)>>31u;
    uint level = flags.x | (flags.y<<1u);
    uint demand = ((2u<<level)-1u)<<20u;
#else
    const uint demand = 1u<<20u;
#endif
    if (imageLoad(aoMask,slot).x>=demand) return;
    if (imageAtomicOr(aoMask,slot,demand)!=0u) return;
    uint i = imageAtomicAdd(aoCount,ivec2(0),1u);
    if (i>=tileCapacity) return;
    vec4 bounds = texelFetch(colortex4,p,0);
    imageStore(aoJobs,tileFor(i),uvec4(cellID(cell),packUnorm2x16(bounds.xy),
                                      packUnorm2x16(bounds.zw),0u));
    imageAtomicOr(aoMask,slot,i+1u);
}
#else
layout(local_size_x=1) in;
const ivec3 workGroups = ivec3(1,1,1);
void main() {}
#endif
