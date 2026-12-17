#define GBUFFER_SHADER
#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Dome.glsl"
in vec3 shadowNdc;
in vec2 uv;
in float opacity;
/* RENDERTARGETS: 0,1 */
layout(location=0) out vec4 entry;
layout(location=1) out vec4 layers;
void main() {
#ifndef CAST_SHADOWS
    discard;
#endif
    // The dome bends large triangles. Evaluate their plane at the inverse
    // warped sample instead of interpolating Z across the warped vertices.
    vec3 plane = cross(dFdx(shadowNdc),dFdy(shadowNdc));
    vec2 q = gl_FragCoord.xy*(2.0/float(shadowMapResolution))-1.0;
    vec2 xy = shadowSquareInverse(q, float(SHADOW_CENTRAL_WEIGHT) * 1e-2);
    float dz = dot(plane.xy,shadowNdc.xy-xy);
    gl_FragDepth = gl_FragCoord.z + (abs(plane.z)>1e-12 ? clamp(0.5*dz/plane.z,-0.001,0.001) : 0.0);
    // Basic geometry shares this pass with textured casters. A missing
    // UV stream is constant across the primitive, even after UV transforms.
    if (all(equal(fwidth(uv),vec2(0.0)))) {
        if (renderStage==MC_RENDER_STAGE_DEBUG || renderStage==MC_RENDER_STAGE_OUTLINE ||
            opacity<=0.003) discard;
        entry = vec4(0.0,0.04,0.0,1.0);
        layers = vec4(0.0);
        return;
    }
    float a = texture(gtexture,uv).a * opacity;
    if (a <= 0.003) discard;
#ifdef SHADOW_WATER
    bool translucent = true;
#else
    bool translucent = renderStage == MC_RENDER_STAGE_TERRAIN_TRANSLUCENT
                    || renderStage == MC_RENDER_STAGE_TRIPWIRE;
#endif
    if (!translucent && a < alphaTestRef) discard;
    if (!translucent) a = 1.0;
    // Keep specular data at the opaque entry. The second target accumulates
    // 1-product(1-alpha) independently of any opaque surface behind it.
    entry = translucent ? vec4(0.0) : vec4(texture(specular,uv).rgb,1.0);
    layers = translucent ? vec4(texture(specular,uv).rgb*a,a) : vec4(0.0);
}
