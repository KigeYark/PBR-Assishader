#define GBUFFER_SHADER
#define FORWARD_PASS
#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"
#ifdef RENDER_LIGHTING
#include "/libs/Atmosphere.glsl"
#include "/libs/Shadows.glsl"
#endif
#ifdef TRANSLUCENT_TERRAIN
flat in int waterSurface;
#endif
in mat3 tbn;
in vec3 viewPos;
#if defined TRACE_TRANSLUCENT && defined TRANSLUCENT_TERRAIN
#include "/libs/Reflections.glsl"
#endif
in vec2 lmcoord;
in vec2 uv;
in vec4 vcol;
/* RENDERTARGETS: 1,5 */
layout(location=0) out vec4 scene;
layout(location=1) out vec4 warning;
void main() {
// Forward materials have no Smith term. Keep the underlying BRDF visible.
#if defined PREVIEW_SMITH || (TXAO == 4 && !defined DEBUG_TRANSLUCENT)
    discard;
#endif
    vec4 color = texture(gtexture,uv)*vec4(1,1,1,vcol.a);
    if (color.a < 0.001) discard;
#ifdef PARTICLE_PASS
    vec4 data = vec4(0.5,0.5,1.0,0.0);
    vec3 local = vec3(0,0,1);
    vec3 n = local;
#else
    vec4 data = texture(normals,uv);
    vec2 xy = data.xy*2.0-1.0;
#ifdef RENDER_LIGHTING
    if (showAlbedoPreview()) xy = lightingXY(data.xy);
#endif
    vec3 local = vec3(xy,sqrt(max(0.0,1.0-dot(xy,xy))));
    vec3 n = normalize(tbn*local);
#endif
    vec3 v = -normalize(viewPos);
    vec4 spec = texture(specular,uv);
    warning = vec4(0);
#if TXAO == 4
    scene = vec4(vec3(mix(1.0,data.b,TXAO_STRENGTH)),1);
    return;
#endif
    if (!showAlbedoPreview()) {
#ifndef DEBUG_TRANSLUCENT
        discard;
#endif
#if SHOW_SPECULAR == 1
        scene = vec4(spec.rgb,1);
#elif defined USE_TBN
        scene = vec4(n*0.5+0.5,1);
#else
        scene = vec4(local*0.5+0.5,1);
#endif
        warning.a = 1.0;
        return;
    }
    vec3 albedo = srgbToLinear(color.rgb)*vcol.rgb;
#ifdef RENDER_LIGHTING
    vec3 l = normalize(shadowLightPosition);
    vec2 localLM = localLight(lmcoord);
    vec3 sky = linearSky*localLM.y;
    float lightVisibility = shadowLight(viewPos,normalize(tbn[2]),0.0).x;
#if defined TRACE_TRANSLUCENT && defined TRANSLUCENT_TERRAIN
    vec3 reflected = backgroundReflection(viewPos,n,-v,square(1.0-spec.r),lightVisibility,localLM.y)*SSR_STRENGTH;
#else
    vec3 reflected = reflectionSky(reflect(-v,n),lightVisibility,square(1.0-spec.r),localLM.y);
#endif
    float f0 = spec.g >= 230.0/255.0 ? 0.04 : spec.g;
    float reflection = roughFresnel(vec3(f0),abs(dot(v,n)),square(1.0-spec.r)).x;
    float diffuse = (1.0-reflection)*color.a;
#ifdef PARTICLE_PASS
    // Fade the entire billboard, including highlights, with particle alpha.
    reflection *= color.a;
#endif
    vec3 direct = directLight*lightVisibility;
    float gloss = mix(4.0,512.0,square(spec.r));
    vec3 highlight = pow(saturate(dot(reflect(-l,n),v)),gloss)*direct;
    vec3 illumination = blockIrradiance(localLM.x,mix(1.0,data.b,TXAO_STRENGTH))+sky*AMBIENT_LIGHT_STRENGTH+direct*saturate(dot(n,l))/Pi;
    // ONE, ONE_MINUS_SRC_ALPHA leaves 1-reflection-diffuse for the background.
    scene = vec4(reflection*(reflected+highlight)+diffuse*albedo*illumination,reflection+diffuse);
#else
    scene = vec4(color.a*albedo,color.a);
#endif
}
