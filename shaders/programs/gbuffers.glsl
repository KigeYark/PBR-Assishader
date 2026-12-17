#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"

#ifdef VERTEX_STAGE
#include "/libs/Attributes.glsl"

out vec2 lmcoord;
out vec2 uv;
out vec4 vcol;
out mat3 tbn;
out vec3 viewPos;
#ifdef TRANSLUCENT_TERRAIN
flat out int waterSurface;
#endif
#ifdef NEED_SPRITE_BOUNDS
flat out vec4 vSpriteBounds;
#endif

void main() {
#ifdef TRANSLUCENT_TERRAIN
    waterSurface = int(mc_Entity.x)==10001 ? 1 : 0;
#endif
#ifdef PARTICLE_PASS
#ifndef RENDER_PARTICLES
    gl_Position = vec4(2.0,2.0,2.0,1.0);
    return;
#endif
    // Particle vertices have no normal, tangent or block sprite attributes.
    viewPos = (modelViewMatrix * vec4(vaPosition,1.0)).xyz;
    tbn = mat3(1.0);
#ifdef NEED_SPRITE_BOUNDS
    vSpriteBounds = vec4(0.0);
#endif
#else
    viewPos = (modelViewMatrix * vec4(vaPosition + chunkOffset, 1.0)).xyz;
#endif
    lmcoord = lightmapUV(ivec2(vaUV2));
    uv = vec2(textureMatrix * vec4(vaUV0, 0.0, 1.0));
    vcol = vec4(srgbToLinear(vaColor.rgb), vaColor.a);
#ifndef PARTICLE_PASS
#ifdef NEED_SPRITE_BOUNDS
    vec2 midUv = vec2(textureMatrix * vec4(mc_midTexCoord, 0.0, 1.0));
    vec2 extent = abs(uv - midUv);
    vSpriteBounds = vec4(midUv - extent, midUv + extent);
#endif

    vec3 vnormal = normalize(normalMatrix * vaNormal);
    vec3 tangent = normalize(normalMatrix * at_tangent.xyz);
    tangent = normalize(tangent - dot(tangent, vnormal) * vnormal);
    vec3 bitangent = normalize(cross(tangent, vnormal) * at_tangent.w);
    tbn = mat3(tangent, bitangent, vnormal);
#endif

    gl_Position = projectionMatrix * vec4(viewPos, 1.0);
}
#endif

#ifdef FRAGMENT_STAGE

#if defined LOCAL_TEXTURE_AO && defined NEED_SPRITE_BOUNDS && defined ENTITY_HBTXAO
#include "/libs/HeightBasedTXAO.glsl"
#endif

in vec2 lmcoord;
in vec2 uv;
in vec4 vcol;
in mat3 tbn;
in vec3 viewPos;
#ifdef NEED_SPRITE_BOUNDS
flat in vec4 vSpriteBounds;
#endif

float calcNormalZ(vec2 normalXY) {
    float xyLengthSquared = dot(normalXY, normalXY);
    return xyLengthSquared <= 1.0
        ? sqrt(1.0 - xyLengthSquared)
        : 0.0;
}

layout(location = 0) out vec4 normalAO;
layout(location = 1) out vec4 albedo;
layout(location = 2) out vec4 material;
#ifdef NEED_SPRITE_BOUNDS
layout(location = 3) out vec2 atlasUV;
layout(location = 4) out vec4 spriteBounds;
    #ifdef SEE_THROUGH
/* RENDERTARGETS: 0,1,2,3,4,9 */
layout(location=5) out vec2 lightUV;
    #else
/* RENDERTARGETS: 0,1,2,3,4,5,9 */
layout(location=6) out vec2 lightUV;
layout(location = 5) out vec4 warning;
    #endif
#else
    #ifdef SEE_THROUGH
/* RENDERTARGETS: 0,1,2,9 */
layout(location=3) out vec2 lightUV;
    #else
/* RENDERTARGETS: 0,1,2,5,9 */
layout(location=4) out vec2 lightUV;
layout(location = 3) out vec4 warning;
    #endif
#endif
#ifdef SEE_THROUGH
layout(rg16f) uniform image2D colorimg5;
#endif

void main() {
#if defined AO_ATLAS && !defined LOCAL_TEXTURE_AO
    // Evaluate before alpha discard so derivatives stay on this primitive.
    // |det(dUV/dpixel)| is texels per screen pixel, including foreshortening.
    vec2 grid = uv*vec2(textureSize(normals,0));
    vec2 dx = dFdx(grid), dy = dFdy(grid);
    float density = abs(dx.x*dy.y-dx.y*dy.x);
    uint level = density>=1.0 ? 0u : density>=0.25 ? 1u : density>=0.0625 ? 2u : 3u;
#endif
    lightUV = lmcoord;
    albedo = texture(gtexture, uv);
#ifdef PARTICLE_PASS
    if (albedo.a*vcol.a < 0.1) discard;
#elif defined LOCAL_TEXTURE_AO
    // Ordered coverage for draws with no separate translucent pass.
    const int bayer[16] = int[16](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);
    ivec2 cell = ivec2(gl_FragCoord.xy) & 3;
    if (albedo.a * vcol.a <= (float(bayer[cell.x + 4*cell.y])+0.5)/16.0) discard;
#else
    if (albedo.a < alphaTestRef) discard;
#endif
#if TXAO == 4 && !defined PREVIEW_SMITH
    albedo = vec4(1.0);
#else
    albedo = vec4(srgbToLinear(albedo.rgb) * vcol.rgb, 1.0);
#endif
    ivec2 specSize = textureSize(specular, 0);
    ivec2 specPixel = clamp(ivec2(uv * vec2(specSize)), ivec2(0), specSize - 1);
    material = texelFetch(specular, specPixel, 0);

#ifdef PARTICLE_PASS
    // Both oct-encoded normals are view-space +Z. Skip block atlas AO.
    normalAO = vec4(0.0);
    albedo.a = 1.0;
#ifdef NEED_SPRITE_BOUNDS
    atlasUV = vec2(-1.0,1.0);
    spriteBounds = vec4(0.0);
#endif
#ifndef SEE_THROUGH
    warning = vec4(0.0);
#endif
#else
    vec4 normalSample = texture(normals, uv);
    albedo.a = normalSample.b;
#ifdef NEED_SPRITE_BOUNDS
    spriteBounds = vSpriteBounds;
#ifdef LOCAL_TEXTURE_AO
    // The draw's normal map is no longer bound in deferred. Resolve here
    // while the mesh UVs, material and the actual texture still match.
    float visibility = mix(1.0, normalSample.b, TXAO_STRENGTH);
#ifdef ENTITY_HBTXAO
#if TXAO != 4
    if (showAlbedoPreview())
#endif
    {
        ivec2 size = textureSize(normals, 0);
        vec2 lo = vSpriteBounds.xy;
        vec2 hi = vSpriteBounds.zw;
        if (any(greaterThan(size, ivec2(1))) && all(greaterThan(hi, lo))) {
            visibility = HeightBasedTXAO(normals, uv, lo, hi,
                square(1.0 - material.r), screenNoise(gl_FragCoord.xy, 0));
        }
    }
#endif
    atlasUV = vec2(-1.0, visibility);
#else
#ifdef AO_ATLAS
    // Atlas UVs are nonnegative. Use the two sign bits for the grid
    // level, retaining the full mantissas and the -1 entity sentinel.
    vec2 coord = clamp(uv,0.0,0.99999994);
    atlasUV = uintBitsToFloat(floatBitsToUint(coord) | (uvec2(level,level>>1u)<<31u));
#else
    atlasUV = uv;
#endif
#endif
#endif
#if TXAO == 4 && !defined PREVIEW_SMITH
    normalAO = vec4(0.0);
#ifndef SEE_THROUGH
    warning = vec4(0.0);
#endif
#else
    vec2 tangentNormalXY = normalSample.xy * 2.0 - 1.0;
#ifdef RENDER_LIGHTING
    if (showAlbedoPreview()) tangentNormalXY = lightingXY(normalSample.xy);
#endif
    float tangentNormalLength = length(tangentNormalXY);
    vec3 tangentNormal = vec3(tangentNormalXY, calcNormalZ(tangentNormalXY));
    vec3 viewNormal = normalize(tbn * tangentNormal);
    // Lighting needs view space. Reuse RGB for the selected debug space
    // only when the lighting path will not read it.
    vec3 outputNormal = viewNormal;
#if SHOW_SPECULAR == 0 && !defined(USE_TBN)
    if (!showAlbedoPreview()) outputNormal = tangentNormal;
#endif
#ifdef FIX_BACKFACING_NORMALS
#if defined RENDER_LIGHTING && (TXAO != 4 || defined PREVIEW_SMITH)
    // Keep the original viewNormal for debug colors and warnings.
    if (showAlbedoPreview()) {
        vec3 V = -normalize(viewPos);
        float facing = dot(viewNormal, V);
        if (facing < 0.0) {
            vec3 vertexNormal = normalize(tbn[2]);
            float vertexFacing = dot(vertexNormal, V);
            if (vertexFacing > 0.0) {
                // Reach the visible hemisphere even at grazing angles,
                // then ease the remaining distance to the vertex normal.
                float horizon = -facing / (vertexFacing - facing);
                float blend = mix(horizon, 1.0, smoothstep(0.0, 0.25, -facing));
                outputNormal = normalize(mix(viewNormal, vertexNormal, blend));
            } else {
                // Two-sided surfaces can have a backfacing vertex normal too.
                outputNormal = normalize(mix(viewNormal, vertexNormal, smoothstep(0.0, 0.25, -facing)));
            }
        }
    }
#endif
#endif
    normalAO = vec4(encodeNormal(outputNormal), encodeNormal(tbn[2]));

    vec4 mark = vec4(0.0);
#if SHOW_SPECULAR == 0
    bool warn;
    float warningValue;
    float warningStart;
    float warningEnd;

#ifdef USE_TBN
    warningValue = dot(-normalize(viewPos), viewNormal);
    warningStart = 1.0 - WARNING_LENGTH;
    warningEnd = 0.0;
    warn = warningValue < warningStart;
#else
    warningValue = tangentNormalLength;
    warningStart = WARNING_LENGTH;
    warningEnd = 1.0;
    warn = warningValue > warningStart;
#endif

    if (warn) {
        float mixCol = remapSaturate(warningStart, warningEnd, warningValue);
        vec3 writeCol = mix(vec3(1.0, 1.0, 0.0), vec3(1.0, 0.0, 0.0), mixCol);
        mark = vec4(writeCol, 1.0);
    }
#endif
#ifdef SEE_THROUGH
    if (mark.a > 0.0) imageStore(colorimg5, ivec2(gl_FragCoord.xy), mark);
#else
    warning = mark;
#endif
#endif
#endif
}
#endif
