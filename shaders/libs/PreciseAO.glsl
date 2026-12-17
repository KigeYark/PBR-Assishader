#include "/libs/HeightBasedTXAO.glsl"
layout(local_size_x=16,local_size_y=16) in;
const vec2 workGroupsRender = vec2(1.0,1.0);
layout(rg32ui) uniform writeonly uimage2D preciseAO;

// Pack expensive misses into consecutive lanes within each 16x16 tile.
shared uint count;
shared uvec4 jobs[256];
void enqueue(ivec2 pixel) {
    if (any(greaterThanEqual(pixel,ivec2(screenSize))) || texelFetch(depthtex0,pixel,0).r>=1.0) return;
    vec2 atlasUV = texelFetch(colortex3,pixel,0).xy;
    if (atlasUV.x<0.0) return;
    float roughness = square(1.0-texelFetch(colortex2,pixel,0).r);
    vec4 bounds = texelFetch(colortex4,pixel,0);
    // Reproject the receiver. Keep the original subtexel sample position
    // across cache hits so small movements cannot accumulate into drift.
    vec2 grid = atlasUV*vec2(textureSize(colortex5,0));
    ivec2 atlasSizePx = textureSize(colortex5,0);
    ivec2 lo = clamp(ivec2(round(bounds.xy*vec2(atlasSizePx))),ivec2(0),atlasSizePx-1);
    ivec2 hi = clamp(ivec2(round(bounds.zw*vec2(atlasSizePx)))-1,lo,atlasSizePx-1);
    ivec2 center = clamp(ivec2(grid),lo,hi);
    vec4 source = texelFetch(colortex5,center,0);

    float baked = mix(1.0,source.b,TXAO_STRENGTH);
    bool trivial = baked==0.0 || (roughness==0.0 && HBTXAO_SMOOTHNESS_INFLUENCE==1.0);
#if !defined HBTXAO_NORMAL_SLOPE || defined HBTXAO_SLOPE_CLAMP
    if (source.a==1.0) {
#ifdef HBTXAO_NORMAL_SLOPE
        trivial = trivial || HBTXAO_SLOPE_STRENGTH_HIGH==0.0 || all(equal(lightingXY(source.xy),vec2(0)));
#else
        trivial = true;
#endif
    }
#endif
    if (trivial) {
        imageStore(preciseAO,pixel,uvec4(0u,uint(round(baked*65535.0))<<16u,0u,0u));
        return;
    }
    // A mask collision or overflow disables reuse for this pixel only.
    uint ticket = imageLoad(aoMask,addressFor(center)).x & 0x7ffffu;
    uint key = 0u;
    if (ticket>0u && ticket<=tileCapacity) {
        uvec4 job = imageLoad(aoJobs,tileFor(ticket-1u));
        if (job.x==cellID(center) && job.y==packUnorm2x16(bounds.xy) && job.z==packUnorm2x16(bounds.zw))
            key = mixBits(job.w^floatBitsToUint(roughness))|1u;
    }
    uint history = 0u;
    uint lane = gl_LocalInvocationIndex;
    vec3 pos = viewPosition((vec2(pixel)+0.5)*pixelSize,texelFetch(depthtex0,pixel,0).r);
    vec3 world = (gbufferModelViewInverse*vec4(pos,1)).xyz;
    vec4 clip = gbufferPreviousProjection*gbufferPreviousModelView*
                vec4(world+(cameraPosition-previousCameraPosition),1);
    vec2 prevPixel = (clip.xy*(0.5/max(clip.w,0.001))+0.5)*screenSize;
    vec2 local = clamp(grid-vec2(center),0.0,1.0);
    if (key!=0u && clip.w>0.0 && all(greaterThanEqual(prevPixel,vec2(0))) && all(lessThan(prevPixel,screenSize))) {
        // Under foreshortening, the nearest screen pixel need not be
        // the nearest sample in the sprite. Check its bilinear footprint.
        ivec2 origin = ivec2(floor(prevPixel-0.5));
        float best = 0.016;
        uvec2 nextAO = uvec2(0);
        for (int i=0;i<4;++i) {
            ivec2 q = clamp(origin+ivec2(i&1,i>>1),ivec2(0),ivec2(screenSize)-1);
            uvec2 old = texelFetch(colortex6,q,0).rg;
            vec2 delta = abs(unpackUnorm4x8(old.y).xy-local);
            float error = max(delta.x,delta.y);
            if (old.x==key && error<best) {
                best = error;
                nextAO = old;
            }
        }
        if (nextAO.x!=0u) {
#if TXAO_MODE == 1
            history = nextAO.y;
            lane |= 256u; // History can be valid even when its packed value is zero.
            if ((history>>27u)==31u) {
#endif
            imageStore(preciseAO,pixel,uvec4(nextAO,0,0));
            return;
#if TXAO_MODE == 1
            }
#endif
        }
    }
    jobs[atomicAdd(count,1u)] = uvec4(lane,key,packUnorm4x8(vec4(local,0,0)),history);
}

void main() {
#if TXAO != 4
    if (!showAlbedoPreview()) return;
#endif
    uint lane = gl_LocalInvocationIndex;
    if (lane==0u) count=0u;
    barrier();
    enqueue(ivec2(gl_GlobalInvocationID.xy));
    barrier();
    if (lane>=count) return;
    uvec4 job = jobs[lane];
    ivec2 pixel = ivec2(gl_WorkGroupID.xy)*16+ivec2(job.x&15u,(job.x>>4u)&15u);
    vec2 atlasUV = texelFetch(colortex3,pixel,0).xy;
    vec4 bounds = texelFetch(colortex4,pixel,0);
    float roughness = square(1.0-texelFetch(colortex2,pixel,0).r);
#if TXAO_MODE == 1
    // Accumulate 32 noise rotations, then reuse until invalidated.
    float ao = HeightBasedTXAO(colortex5,atlasUV,bounds.xy,bounds.zw,roughness,screenNoise(vec2(pixel),0));
    uint age = 0u;
    if ((job.x&256u)!=0u) {
        age = (job.w>>27u)+1u;
        float old = float((job.w>>16u)&2047u)/2047.0;
        ao = mix(old,ao,1.0/float(age+1u));
        job.z = job.w&65535u;
    }
    uint data = job.y==0u ? uint(round(ao*65535.0))<<16u
                         : job.z | (uint(round(ao*2047.0))<<16u) | (age<<27u);
#else
    float ao = HeightBasedTXAO(colortex5,atlasUV,bounds.xy,bounds.zw,roughness,0.0);
    uint data = job.z | (uint(round(ao*65535.0))<<16u);
#endif
    imageStore(preciseAO,pixel,uvec4(job.y,data,0,0));
}
