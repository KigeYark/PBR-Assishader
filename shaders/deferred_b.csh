#version 460 core
#define DEFERRED_SHADER
#define AO_COMPUTE
#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"
#if defined NEED_SPRITE_BOUNDS && !defined AO_ATLAS
#include "/libs/AtlasAO.glsl"
#include "/libs/PreciseAO.glsl"
#elif defined AO_ATLAS
#include "/libs/AtlasAO.glsl"
layout(r32ui) uniform uimage2D aoOrder;
ivec2 orderSlot(uint index,uint level) { return tileFor(index)+ivec2(0,512*int(level)); }
#include "/libs/HeightBasedTXAO.glsl"
layout(local_size_x=64) in;
const ivec3 workGroups = ivec3(1024,4,1);
void main() {
    uint level = gl_WorkGroupID.y;
    uint count = imageLoad(aoCount,ivec2(level+1u,0)).x;
    uint side = 1u<<level;
    vec2 size = vec2(textureSize(colortex5,0));
    // Every lane evaluates a sample. Small grids share a workgroup.
    for (uint k=gl_GlobalInvocationID.x;k<(count<<(2u*level));k+=gl_NumWorkGroups.x*64u) {
        uint index = k>>(2u*level);
        uint i = imageLoad(aoOrder,orderSlot(index,level)).x;
        ivec2 tile = tileFor(i);
        uvec4 job = imageLoad(aoJobs,tile);
        tile = tileFor(job.w);
        vec2 cell = vec2(job.x&65535u,job.x>>16u);
        ivec2 pt = ivec2(k&(side-1u),(k>>level)&(side-1u));
        vec2 local = side==8u ? clamp(vec2(pt)/7.0,0.002,0.998)
                              : (vec2(pt)+0.5)/float(side);
        float ao = HeightBasedTXAO(colortex5,(cell+local)/size,unpackUnorm2x16(job.y),
                                   unpackUnorm2x16(job.z),1.0,0.0);
        imageStore(aoTiles,tile*8+pt,vec4(ao));
    }
}
#else
layout(local_size_x=1) in;
const ivec3 workGroups = ivec3(1,1,1);
void main() {}
#endif
