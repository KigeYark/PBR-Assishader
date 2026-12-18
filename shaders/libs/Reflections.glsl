#ifdef FORWARD_PASS
uniform sampler2D colortex8;
#define ssrDepth depthtex1
#else
#define ssrDepth depthtex0
#endif
// Perspective projection maps a ray to a straight line in window XYZ.
// Recover view depth only for the final thickness and filter tests.
float viewDistance(float z) {
    return 1.0 / inverseViewDepth(z);
}

vec3 projectPoint(vec3 p) {
    vec4 h = gbufferProjection * vec4(p, 1.0);
    return h.xyz * (0.5 / h.w) + 0.5;
}

float sceneDepth(vec2 coord) {
    return texelFetch(ssrDepth, ivec2(coord * screenSize), 0).r;
}

// Importance sample the GGX lobe before marching so that even depth
// silhouettes and sky hits are blurred, not just the hit albedo.
vec3 roughRay(vec3 incident, vec3 normal, float roughness) {
    vec3 mirror = reflect(incident,normal);
    float alpha = roughness*SSR_ROUGHNESS;
    if (alpha < 0.005) return mirror;
    float phi = 2.0*Pi*screenNoise(gl_FragCoord.xy,2);
    float u = fract(screenNoise(gl_FragCoord.yx,3)+0.41421356*float(frameCounter % 1024));
    vec3 axis = abs(normal.z)<0.99 ? vec3(0,0,1) : vec3(1,0,0);
    vec3 t = normalize(cross(axis,normal));
    vec3 slope = t*cos(phi)+cross(normal,t)*sin(phi);
    vec3 h = normalize(normal+alpha*sqrt(u/max(1.0-u,0.001))*slope);
    vec3 r = reflect(incident,h);
    return normalize(r + normal*max(0.0,-2.0*dot(r,normal)));
}

#if defined SSR_TEMPORAL && !defined FORWARD_PASS
// Retain 11 mantissa bits for depth and store the count in the low 12.
// Fetch the exact texel: filtering would corrupt the count and blur stationary edges.
vec4 temporalReflection(vec3 position, vec3 current, float roughness) {
    vec3 world = (gbufferModelViewInverse*vec4(position,1.0)).xyz;
    vec4 prev = gbufferPreviousModelView*vec4(world+(cameraPosition-previousCameraPosition),1.0);
    vec4 clip = gbufferPreviousProjection*prev;
    vec2 uvPrev = clip.xy*(0.5/max(clip.w,0.001))+0.5;
    uint count = 1u;
    float retention = texelFetch(skyLUT,ivec2(0),0).a;
    if (retention > 0.0 && clip.w > 0.0 && all(greaterThanEqual(uvPrev,vec2(0))) && all(lessThan(uvPrev,vec2(1)))) {
        vec2 pixelPrev = uvPrev*screenSize;
        vec4 old = texelFetch(colortex7,ivec2(pixelPrev),0);
        uint packedDepth = floatBitsToUint(old.a);
        uint samples = uint(float(packedDepth & 4095u)*retention);
        float depth = uintBitsToFloat(packedDepth & ~4095u);
        float motion = length(pixelPrev-gl_FragCoord.xy);
        bool still = motion < 0.01 && all(equal(cameraPosition,previousCameraPosition));
        float tolerance = still ? max(0.001,0.001*depth) : max(0.025,0.012*depth);
        if (samples>0u && depth>0.0 && abs(depth+prev.z)<tolerance) {
            // Moving reflections need a short history, especially near mirrors.
            if (!still) {
                float limit = mix(0.0,12.0,smoothstep(0.005,0.25,roughness*SSR_ROUGHNESS));
                samples = min(samples,uint(limit/(1.0+0.25*motion)));
            }
            count = min(samples+1u,4095u);
            if (samples>0u) current = old.rgb + (current-old.rgb)/float(count);
        }
    }
    return vec4(current,uintBitsToFloat((floatBitsToUint(-position.z) & ~4095u) | count));
}
#endif

// One bit per ray sample, ordered from near to far. Keep a small
// window in registers so independent depth reads can run concurrently.
const int SSR_BATCH = 4;

float rayTime(float index, float jitter, float steps, float first) {
    float t = index >= steps ? 1.0 : (index + jitter - 0.5) / steps;
    return mix(first, 1.0, t * t);
}

uint depthMask(vec3 start, vec3 span, float first, float steps, float jitter, int base) {
    uint bits = 0u;
    for (int lane = 0; lane < SSR_BATCH; ++lane) {
        float t = rayTime(float(base + lane), jitter, steps, first);
        vec3 p = start + span * t;
        float z = sceneDepth(p.xy);
        bits |= (z < 1.0 && p.z >= z) ? (1u << lane) : 0u;
    }
    return bits;
}

// A budget unit is one coarse march step, including the accepted crossing.
bool traceSegment(vec3 position, vec3 normal, vec3 incident, float roughness,
                  int density, inout int budget, out ivec2 pixel, out vec3 hitPos, out vec3 ray, out float fade) {
    ray = reflect(incident,normal);
    if (dot(incident, normal) >= 0.0) return false;
    ray = roughRay(incident,normal,roughness);

#ifdef FORWARD_PASS
    // Keep the reflected ray in the visible hemisphere of the actual face.
    vec3 face = normalize(tbn[2]);
    vec3 up = normalize(gbufferModelView[1].xyz);
    bool waterTop = waterSurface!=0 && isEyeInWater==0 && dot(face,up)>0.5;
    if (waterTop) face = up;
    else if (dot(face,incident)>0.0) face = -face;
    ray = normalize(ray + face*max(0.0,0.002-dot(face,ray)));
#endif

    // Bias by a fraction of a screen pixel, then clip before the perspective divide.
    float footprint = -2.0 * position.z * pixelSize.y / gbufferProjection[1].y;
    vec3 origin = position + normal * max(0.001, footprint * 0.75);
    // March to the near/far plane or viewport edge, whichever comes first.
    float range = max(0.0,2.0*far+origin.z)/max(-ray.z,1e-6);
    if (ray.z > 0.0) range = (-near - origin.z) / ray.z;
    if (range <= 0.0) return false;
    vec3 start = projectPoint(origin);
    vec3 span = projectPoint(origin + range * ray) - start;
    vec2 margin = pixelSize * 0.5;
    vec2 toEdge = mix(start.xy - margin, 1.0 - margin - start.xy, greaterThan(span.xy, vec2(0.0)));
    vec2 clip = toEdge / max(abs(span.xy), vec2(1e-7));
    if (min(clip.x, clip.y) <= 0.0) return false;
    span *= min(1.0, min(clip.x, clip.y));
    vec2 delta = abs(span.xy * screenSize);
    float pixels = max(delta.x, delta.y);
    if (pixels < 2.0) return false;

    float steps = min(float(density), ceil(pixels));
#ifdef FORWARD_PASS
    // Scale the search with the projected ray length, bounded by the quality setting.
    steps = min(ceil(pixels),clamp(ceil(pixels/18.0),float(budget),float(budget)*6.0));
    int limit = int(steps);
#else
    // The budget limits how far we search, never the locations of shared samples.
    int limit = min(int(steps),budget);
#endif
    float jitter = screenNoise(gl_FragCoord.xy, 1);
    float first = 1.25 / pixels;
#ifdef FORWARD_PASS
    // The opaque depth excludes the translucent surface. The first interval
    // can already contain a shoreline, even when the first sample is behind it.
    uint carry = 0u;
#else
    uint carry = 1u; // Opaque rays start on their own depth layer.
#endif
    for (int base = 1; base <= limit; base += SSR_BATCH) {
        uint occupied = depthMask(start, span, first, steps, jitter, base);
        // Only a 0 -> 1 transition can enter geometry. Carry the last bit
        // across batches so a hit at a batch boundary is still detected.
        uint crossings = occupied & ~((occupied << 1u) | carry);
        carry = occupied >> (SSR_BATCH - 1);
        // Ignore padded lanes in the last batch. A rejected silhouette
        // must not hide a later valid intersection in the same window.
        crossings &= (1u << min(SSR_BATCH, limit - base + 1)) - 1u;
        while (crossings != 0u) {
            int index = base + findLSB(crossings);
            crossings &= crossings - 1u;
            float lo = rayTime(float(index - 1), jitter, steps, first);
#ifdef FORWARD_PASS
            if (index==1) lo = 0.0;
#endif
            float hi = rayTime(float(index), jitter, steps, first);
            for (int j = 0; j < 6; ++j) {
                float mid = (lo + hi) * 0.5;
                vec3 q = start + span * mid;
                if (q.z < sceneDepth(q.xy)) lo = mid;
                else hi = mid;
            }
            vec3 hit = start + span * hi;
            float hitDepth = sceneDepth(hit.xy);
            if (hitDepth >= 1.0) return false;
            float surface = viewDistance(hitDepth);
            float gap = viewDistance(hit.z) - surface;
            // A projected pixel spans more world space in the distance.
            // Preserve close contacts and bound leakage across silhouettes.
            float pixelSpan = 2.0 * surface * pixelSize.y / gbufferProjection[1].y;
            float extra = smoothstep(2.0, 12.0, surface) * (0.018 * surface + 3.0 * pixelSpan);
            float thickness = min(2.5, (0.025 + 0.012 * surface + extra)*(1.0+2.0*roughness));
            if (gap >= 0.0 && gap < thickness) {
                vec2 edge = min(hit.xy, 1.0 - hit.xy);
                fade = smoothstep(0.0, 0.055, min(edge.x, edge.y));
                fade *= 1.0 - smoothstep(0.65 * thickness, thickness, gap);
                pixel = ivec2(hit.xy * screenSize);
                hitPos = viewPosition(hit.xy,hitDepth);
#ifdef FORWARD_PASS
                // Compare the opaque pixel center to the actual water plane.
                // A rejected crossing must not hide the next valid hit.
                if (waterTop) {
                    vec3 samplePos = viewPosition((vec2(pixel)+0.5)*pixelSize,hitDepth);
                    if (min(dot(samplePos-position,up),dot(hitPos-position,up))<0.0) continue;
                }
#endif
                budget = max(0,budget-index);
                return true;
            }
        }
    }
    return false;
}

#ifdef FORWARD_PASS
vec3 backgroundReflection(vec3 position, vec3 normal, vec3 incident, float roughness, float lightVisibility, float skyAccess) {
    int remaining = SSR_STEPS/2;
    int density = remaining;
    ivec2 pixel;
    vec3 hitPos,ray;
    float fade;
    bool found = traceSegment(position,normal,incident,roughness,density,remaining,pixel,hitPos,ray,fade);
    vec3 sky = reflectionSky(reflect(incident,normal),lightVisibility,roughness,skyAccess);
    if (!found) return sky;
    return mix(sky,texelFetch(colortex8,pixel,0).rgb,fade);
}
#else
vec3 screenReflection(vec3 position, vec3 normal, vec3 incident, float roughness,
                      float lightVisibility, float skyAccess) {
    int remaining = SSR_STEPS;
    int density = SSR_STEPS;
    int sharedSteps = SSR_STEPS;
    vec3 sum = vec3(0), throughput = vec3(1);
    for (int bounce=0; remaining>0; ++bounce) {
        ivec2 pixel;
        vec3 hitPos,ray;
        float fade;
        int beforeTrace = remaining;
        if (!traceSegment(position,normal,incident,roughness,density,remaining,pixel,hitPos,ray,fade)) break;
        if (fade<1.0) sum += throughput*(1.0-fade)*reflectionSky(reflect(incident,normal),lightVisibility,roughness,skyAccess);
        throughput *= fade;

        vec4 base = texelFetch(colortex1,pixel,0);
        vec4 packedN = texelFetch(colortex0,pixel,0);
        vec3 n = decodeNormal(packedN.xy);
        vec3 geometric = decodeNormal(packedN.zw);
        vec4 m = texelFetch(colortex2,pixel,0);
        vec2 lm = localLight(texelFetch(colortex9,pixel,0).rg);
        float hitDepth = texelFetch(depthtex0,pixel,0).r;
        position = viewPosition((vec2(pixel)+0.5)*pixelSize,hitDepth);
        vec2 sun = shadowLight(position,geometric,scattering(m.b));
        float ao = 1.0;
#if TXAO > 0
        ao = mix(1.0,base.a,TXAO_STRENGTH);
#endif
        // Termination changes only the next ray. Even the last hit uses the
        // same BRDF and a sky fallback, never a diffuse substitute for metal.
        vec3 response;
#if TXAO != 4
        sum += throughput*overlayEmission(pixel,hitDepth);
#endif
        sum += throughput*shadeSurface(n,geometric,-ray,base.rgb,m,ao,sun,lm,response);
        throughput *= response;
        float pores = porosity(m.b);
        float film = wetAmount()*(1.0-0.78*pores);
        normal = normalize(mix(n,filmNormal(n,geometric,pores),film));
        roughness = mix(square(1.0-m.r),0.045+0.13*pores,film);
        incident = ray;
        lightVisibility = sun.x;
        skyAccess = lm.y;
        if (dot(normal,ray)>=0.0 || max(throughput.x,max(throughput.y,throughput.z))<0.001) break;
#if SSR_BOUNCES >= 0
        if (bounce>=SSR_BOUNCES) break;
#endif
        // Until the original budget runs out, extra steps must not move
        // samples on the path shared with remaining-steps mode.
        sharedSteps -= beforeTrace-remaining;
        density = max(2,int(ceil(float(SSR_STEPS)*(1.0-roughness)/float(bounce+2))));
#if SSR_BOUNCES > 0
        remaining = max(remaining,density);
#endif
        if (sharedSteps>=2) density = sharedSteps;
    }
    return sum+throughput*reflectionSky(reflect(incident,normal),lightVisibility,roughness,skyAccess);
}
#endif
