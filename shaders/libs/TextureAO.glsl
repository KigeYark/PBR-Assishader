#ifdef NEED_SPRITE_BOUNDS
#include "/libs/HeightBasedTXAO.glsl"
#endif

#ifdef AO_ATLAS
#include "/libs/AtlasAO.glsl"
#elif defined NEED_SPRITE_BOUNDS
#define CACHE_AO
uvec2 nextAO = uvec2(0);
layout(rg32ui) uniform readonly uimage2D preciseAO;
#endif

float textureVisibility(ivec2 pixel, float roughness, float bakedAO) {
#if TXAO > 0
#ifdef NEED_SPRITE_BOUNDS
    vec2 atlasUV = texelFetch(colortex3, pixel, 0).xy;
    if (atlasUV.x == -1.0) return atlasUV.y;
#ifdef AO_ATLAS
    vec2 grid = abs(atlasUV)*vec2(textureSize(colortex5,0));
    float tile = lookupAO(ivec2(grid),fract(grid),roughness);
    // An overflow or hash collision retains the material's baked AO.
    return tile>=0.0 ? tile : mix(1.0,bakedAO,TXAO_STRENGTH);
#else
    nextAO = imageLoad(preciseAO,pixel).rg;
#if TXAO_MODE == 1
    if (nextAO.x!=0u) return float((nextAO.y>>16u)&2047u)/2047.0;
#endif
    return float(nextAO.y>>16u)/65535.0;
#endif
#else
    return mix(1.0, bakedAO, TXAO_STRENGTH);
#endif
#else
    return 1.0;
#endif
}
