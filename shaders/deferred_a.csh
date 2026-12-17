#version 460 core
#define DEFERRED_SHADER
#define AO_COMPUTE
#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"
#ifdef NEED_SPRITE_BOUNDS
#include "/libs/AtlasAO.glsl"
#include "/libs/HeightBasedTXAO.glsl"
#ifdef AO_ATLAS
layout(r32ui) uniform uimage2D aoOrder;
layout(r32ui) uniform uimage2D aoOwners;
layout(rg32ui) uniform uimage2D aoTags;
#endif

// Hash once per visible texel, including wrapped neighbors. A diagonal
// tie can advance both axes, so cover the entire reachable square.
uint footprintKey(uvec3 job, ivec2 cell) {
    ivec2 size = textureSize(colortex5,0);
    ivec2 lo = clamp(ivec2(round(unpackUnorm2x16(job.y)*vec2(size))),ivec2(0),size-1);
    ivec2 extent = clamp(ivec2(round(unpackUnorm2x16(job.z)*vec2(size))),lo+1,size)-lo;
    uint h = mixBits(job.x)^mixBits(job.y+0x9e3779b9u)^mixBits(job.z);
    for (int y=-HBTXAO_STEP;y<=HBTXAO_STEP;++y)
    for (int x=-HBTXAO_STEP;x<=HBTXAO_STEP;++x) {
        ivec2 p = txaoWrapPixel(cell+ivec2(x,y),lo,extent);
        uint v = packUnorm4x8(texelFetch(colortex5,p,0));
        h = (h^v)*16777619u;
        h = (h<<13u)|(h>>19u);
    }
    return mixBits(h);
}

layout(local_size_x=64) in;
const ivec3 workGroups = ivec3(4096,1,1);
void main() {
    uint i = gl_GlobalInvocationID.x;
    if (i>=min(imageLoad(aoCount,ivec2(0)).x,tileCapacity)) return;
    uvec4 job = imageLoad(aoJobs,tileFor(i));
    ivec2 cell = ivec2(job.x&65535u,job.x>>16u);
    uint key = footprintKey(job.xyz,cell);
#ifdef AO_ATLAS
    uint level = uint(gridLevel(imageLoad(aoMask,addressFor(cell)).x));
    // The visible list is unordered. Claim a stable physical tile before
    // consulting its persistent tag. Odd strides visit every slot.
    uint hash = mixBits(job.x);
    uint slot = hash & (tileCapacity-1u);
    uint stride = (hash>>16u)|1u;
    while (imageAtomicCompSwap(aoOwners,tileFor(slot),0u,1u)!=0u)
        slot = (slot+stride)&(tileCapacity-1u);
    imageStore(aoJobs,tileFor(i),uvec4(job.xyz,slot));
    uvec2 tag = uvec2(job.x+1u,key^mixBits(level));
    if (all(equal(imageLoad(aoTags,tileFor(slot)).xy,tag))) return;
    imageStore(aoTags,tileFor(slot),uvec4(tag,0,0));
    uint index = imageAtomicAdd(aoCount,ivec2(level+1u,0),1u);
    imageStore(aoOrder,tileFor(index)+ivec2(0,512*int(level)),uvec4(i));
#else
    imageStore(aoJobs,tileFor(i),uvec4(job.xyz,key));
#endif
}
#else
layout(local_size_x=1) in;
const ivec3 workGroups = ivec3(1,1,1);
void main() {}
#endif
