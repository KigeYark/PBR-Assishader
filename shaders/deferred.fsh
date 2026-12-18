#version 460 core
#define DEFERRED_SHADER
uniform sampler2D colortex9;
#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"
#include "/libs/TextureAO.glsl"
vec2 uv = gl_FragCoord.xy * pixelSize;
#ifdef RENDER_LIGHTING
#include "/libs/Atmosphere.glsl"
#include "/libs/Shadows.glsl"
#endif
#if defined RENDER_LIGHTING || defined PREVIEW_SMITH
#include "/libs/Lighting.glsl"
#endif
#ifdef TRACE_REFLECTIONS
#include "/libs/Reflections.glsl"
#endif

#if defined TRACE_REFLECTIONS && defined SSR_TEMPORAL
#ifdef CACHE_AO
#ifdef TRACE_TRANSLUCENT
/* RENDERTARGETS: 1,7,6,8 */
layout(location=3) out vec4 opaqueScene;
#else
/* RENDERTARGETS: 1,7,6 */
#endif
layout(location=2) out uvec2 savedAO;
#else
#ifdef TRACE_TRANSLUCENT
/* RENDERTARGETS: 1,7,8 */
layout(location=2) out vec4 opaqueScene;
#else
/* RENDERTARGETS: 1,7 */
#endif
#endif
layout(location=1) out vec4 history;
#else
#ifdef CACHE_AO
#ifdef TRACE_TRANSLUCENT
/* RENDERTARGETS: 1,6,8 */
layout(location=2) out vec4 opaqueScene;
#else
/* RENDERTARGETS: 1,6 */
#endif
layout(location=1) out uvec2 savedAO;
#else
#ifdef TRACE_TRANSLUCENT
/* RENDERTARGETS: 1,8 */
layout(location=1) out vec4 opaqueScene;
#else
/* RENDERTARGETS: 1 */
#endif
#endif
#endif
layout(location=0) out vec4 preview;

void renderScene() {
    ivec2 pixel = ivec2(gl_FragCoord.xy);
#if defined TRACE_REFLECTIONS && defined SSR_TEMPORAL
    history = vec4(linearSky, 0.0); // Sky radiance, no valid surface depth.
#endif
#ifdef CACHE_AO
    savedAO = uvec2(0);
#endif
    float depth = texelFetch(depthtex0,pixel,0).r;
#if TXAO != 4
    if (!showAlbedoPreview()) {
#if SHOW_SPECULAR == 1
        preview = vec4(texelFetch(colortex2,pixel,0).rgb,1);
#else
        preview = vec4(decodeNormal(texelFetch(colortex0,pixel,0).xy)*0.5+0.5,1);
#endif
        return;
    }
#endif
    if (depth >= 1.0) {
#ifdef PREVIEW_SMITH
        preview = vec4(0,0,0,1);
#elif TXAO == 4
        preview = vec4(skyColor,1);
#elif defined RENDER_LIGHTING
        vec3 dir = normalize(viewPosition(uv,0.5));
        vec4 moon = texelFetch(colortex1,pixel,0);
        vec3 disc = srgbToLinear(moon.rgb)*moon.a*directLight*22.0;
        preview = vec4(visibleSky(dir,disc),1);
#else
        preview = texelFetch(colortex1,pixel,0);
#endif
        return;
    }
    vec4 albedo = texelFetch(colortex1,pixel,0);
    vec4 material = texelFetch(colortex2,pixel,0);
    float roughness = square(1.0-material.r);
    float visibility = textureVisibility(pixel,roughness,albedo.a);
#ifdef CACHE_AO
    savedAO = nextAO;
#endif
#if TXAO == 4 && !defined PREVIEW_SMITH
    preview = vec4(vec3(visibility),1);
#elif defined RENDER_LIGHTING || defined PREVIEW_SMITH
    vec4 packedN = texelFetch(colortex0,pixel,0);
    vec3 normal = decodeNormal(packedN.xy);
    vec3 geometric = decodeNormal(packedN.zw);
    vec3 position = viewPosition(uv,depth);
    vec3 viewDir = normalize(-position);
    vec2 lm = localLight(texelFetch(colortex9,pixel,0).rg);
#ifdef RENDER_LIGHTING
    vec2 sun = shadowLight(position, geometric, scattering(material.b));
    float pores = porosity(material.b);
    float film = wetAmount()*(1.0-0.78*pores);
    vec3 rayN = normalize(mix(normal,filmNormal(normal,geometric,pores),film));
    float width = mix(roughness,0.045+0.13*pores,film);
#ifdef TRACE_REFLECTIONS
    vec3 secondaryLight;
    vec3 incoming = screenReflection(position,rayN,-viewDir,width,sun.x,lm.y,secondaryLight);
#ifdef SSR_TEMPORAL
    incoming = temporalReflection(position,incoming,width);
    history = vec4(incoming,-position.z);
#endif
    incoming = (incoming+secondaryLight)*SSR_STRENGTH;
#else
    vec3 incoming = reflectionSky(reflect(-viewDir,rayN),sun.x,width,lm.y);
#endif
#else
    // Material response under unit illumination, independent of the scene.
    vec2 sun = vec2(1,0);
    vec3 incoming = vec3(1);
#endif
    vec3 response;
    vec3 local = shadeSurface(normal,geometric,viewDir,albedo.rgb,
                              material,visibility,sun,lm,response);
    preview = vec4(local+response*incoming,1);
#else
    preview = vec4(albedo.rgb,1);
#endif
}

void main() {
    preview = vec4(0.0);
    renderScene();
#if TXAO != 4
    // Eye and glint overlays can also be drawn without a depth-writing base.
    if (showAlbedoPreview()) {
        ivec2 pixel = ivec2(gl_FragCoord.xy);
        preview.rgb += overlayEmission(pixel,texelFetch(depthtex0,pixel,0).r);
    }
#endif
    // Forward passes accumulate coverage with ONE, ONE_MINUS_SRC_ALPHA.
    preview.a = 0.0;
#ifdef TRACE_TRANSLUCENT
    opaqueScene = preview;
#endif
}
