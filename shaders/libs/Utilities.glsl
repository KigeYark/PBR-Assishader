// Requires Uniforms.glsl and Settings.glsl.
#define saturate(x) clamp(x,0.,1.)
#define remap(a,b,x) (((x)-(a))/((b)-(a)))
#define remapSaturate(a,b,x) saturate(remap(a,b,x))

float square(float x) { return x * x; }

float pow5(float x) { return square(square(x)) * x; }

bool showAlbedoPreview() {
#ifdef PREVIEW_SMITH
    return true;
#else
    return RENDER_MODE == 3
        || (RENDER_MODE == 1 && cam_isSneaking)
        || (RENDER_MODE == 2 && !cam_isSneaking);
#endif
}

// Normal encoding
vec2 lightingXY(vec2 raw) {
    vec2 xy = raw*2.0-1.0;
    return mix(xy,vec2(0.0),lessThanEqual(abs(xy),vec2(1.001/255.0)));
}
vec2 octSign(vec2 v) { return mix(vec2(-1.0),vec2(1.0),greaterThanEqual(v,vec2(0.0))); }
vec2 encodeNormal(vec3 n) {
    n /= max(dot(abs(n),vec3(1.0)),1e-7);
    return n.z >= 0.0 ? n.xy : (1.0-abs(n.yx))*octSign(n.xy);
}
vec3 decodeNormal(vec2 p) {
    vec3 n = vec3(p,1.0-abs(p.x)-abs(p.y));
    n.xy -= octSign(n.xy)*max(0.0,-n.z);
    return normalize(n);
}

// IEC sRGB transfer functions for color only. Material channels are data.
vec3 srgbToLinear(vec3 c) {
    c = max(c, vec3(0.0));
    return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92,
               lessThanEqual(c, vec3(0.04045)));
}

vec3 linearToSrgb(vec3 c) {
    c = max(c, vec3(0.0));
    return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92,
               lessThanEqual(c, vec3(0.0031308)));
}

vec3 viewPosition(vec2 uv, float depth) {
    vec4 p = gbufferProjectionInverse * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
    return p.xyz / p.w;
}

float inverseViewDepth(float z) {
    return gbufferProjectionInverse[2].w*(2.0*z-1.0)+gbufferProjectionInverse[3].w;
}

vec4 boxBlurDirectionalColored(sampler2D tex, vec2 uv, vec2 d, float r) {
    vec4 c = vec4(0.0);
    for(float i = -r + .5; i <= r; i += 2.0) {
        c += texture(tex, uv + d*i);
    }
    return c + texture(tex, uv + d*r)*.5;
}

#if defined DEFERRED_SHADER || defined COMPOSITE_SHADER || defined FINAL_SHADER || defined LOCAL_TEXTURE_AO || defined FORWARD_PASS
// Wrap a toroidal blue-noise tile. Shift ranks by the golden ratio each
// frame using fixed-point arithmetic to avoid drift at high frame counts.
float screenNoise(vec2 pixel, int stream) {
    ivec2 coord = (ivec2(pixel) + ivec2(47, 71) * stream) & ivec2(127);
    float rank = texelFetch(noisetex, coord, 0).r * (255.0 / 256.0);
    uint phase = (uint(frameCounter) * 0x9e3779b9u) >> 8u;
    return fract(rank + float(phase) * (1.0 / 16777216.0));
}
#endif

// Vanilla lightmap texel centers (0.5..15.5)/16, interpolated on the mesh.
vec2 lightmapUV(ivec2 uv2) {
    return (vec2(uv2)+8.0)/256.0;
}
// x = inverse-square block irradiance, y = local sky accessibility.
vec2 localLight(vec2 lmcoord) {
    vec2 level = clamp(lmcoord*16.0-0.5,0.0,15.0);
    vec2 result = vec2(0,1);
#ifdef LOCAL_SKYLIGHT
    result.y = level.y/15.0;
#endif
    result.x = min(level.x,1.0)/square(16.0-level.x) * BLOCK_LIGHT_STRENGTH;
    return result;
}
vec3 blockIrradiance(float strength, float visibility) {
#if TXAO >= 2
    strength *= visibility;
#endif
    return vec3(1.0,0.72,0.42)*strength;
}

// Lagarde's roughness-dependent grazing reflectance.
vec3 roughFresnel(vec3 f0, float cosTheta, float roughness) {
    vec3 f90 = max(vec3(1.0-roughness),f0);
    return f0 + (f90-f0)*pow5(1.0-saturate(cosTheta));
}

// One scene pulse per 2*pi. The atlas shares its phase at twice the rate.
#if defined FINAL_SHADER || defined COMPOSITE_SHADER
float warningPulse(float rate) {
    float phase = frameTimeCounter * FADE_SPEED * rate;
    float envelope = square(cos(phase * 0.5));
    float width = sin(phase) < 0.0 ? 0.015 : 0.1;
    return smoothstep(1.0 - width, 1.0, envelope);
}
#endif

#ifdef DEFERRED_SHADER
vec3 overlayEmission(ivec2 pixel, float depth) {
    vec4 layer = texelFetch(colortex10,pixel,0);
    // Allow half-float rounding at equal depth.
    return layer.a * 1.001 + 1e-5 >= inverseViewDepth(depth) ? layer.rgb : vec3(0);
}
#endif
