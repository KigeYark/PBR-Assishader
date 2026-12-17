// One variable grid in an 8x8 tile per visible source texel. The mask is rebuilt every frame
// to track animated sprites. Queue entries keep the full atlas coordinate.
layout(r32ui) uniform uimage2D aoMask;
layout(r32ui) uniform uimage2D aoCount;
layout(rgba32ui) uniform uimage2D aoJobs;
#ifdef AO_ATLAS
layout(r8) uniform image2D aoTiles;
#endif
const uint tileCapacity = 512u*512u;

ivec2 tileFor(uint i) { return ivec2(i&511u,i>>9u); }
ivec2 addressFor(ivec2 cell) { return cell & 2047; }
uint cellID(ivec2 cell) { return uint(cell.x) | (uint(cell.y)<<16u); }

// Bits 0..18 contain the one-based ticket, bits 20..23 hold demand.
int gridLevel(uint entry) { return findMSB(entry)-20; }

uint mixBits(uint v) {
    v ^= v >> 16; v *= 0x7feb352du;
    v ^= v >> 15; v *= 0x846ca68bu;
    return v ^ (v >> 16);
}

#if defined AO_ATLAS && !defined AO_COMPUTE
uniform sampler2D aoTileSampler;
float lookupAO(ivec2 cell, vec2 local, float roughness) {
    uint entry = imageLoad(aoMask,addressFor(cell)).x;
    uint ticket = entry & 0x7ffffu;
    if (ticket==0u || ticket>tileCapacity) return -1.0;
    ivec2 tile = tileFor(ticket-1u);
    // Larger atlases can alias a mask entry. Never use a different tile.
    uvec4 job = imageLoad(aoJobs,tile);
    if (job.x != cellID(cell)) return -1.0;
    tile = tileFor(job.w);
    // Hardware bilinear filtering stays inside the first and last centers.
    float side = float(1<<gridLevel(entry));
    vec2 offset = side==8.0 ? local*7.0 : clamp(local*side-0.5,0.0,side-1.0);
    vec2 samplePos = vec2(tile*8)+0.5+offset;
    float value = textureLod(aoTileSampler,samplePos/4096.0,0.0).r;
    float baked = mix(1.0,texelFetch(colortex5,cell,0).b,TXAO_STRENGTH);
    return mix(value,baked,(1.0-roughness)*HBTXAO_SMOOTHNESS_INFLUENCE);
}
#endif
