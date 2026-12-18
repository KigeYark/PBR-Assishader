// Geometry without a reliable tangent frame and color-only overlays.
#define GBUFFER_SHADER
#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"

#if defined TEXTURED_LIT || defined BEAM || defined LIGHTNING
#define SURFACE_PASS
#endif
#if !defined SKY_COLOR && !defined LIGHTNING
#define HAS_UV
#endif

#ifdef VERTEX_STAGE
#include "/libs/Attributes.glsl"
out vec4 tint;
#ifdef HAS_UV
out vec2 uv;
#endif
#ifdef SURFACE_PASS
out vec3 viewPos;
out vec2 lmcoord;
#endif
void main() {
    vec4 pos = modelViewMatrix * vec4(vaPosition,1.0);
    gl_Position = projectionMatrix * pos;
    tint = vaColor;
#ifdef HAS_UV
    uv = (textureMatrix * vec4(vaUV0,0.0,1.0)).xy;
#endif
#ifdef SURFACE_PASS
    viewPos = pos.xyz;
#ifdef TEXTURED_LIT
    lmcoord = lightmapUV(vaUV2);
#else
    lmcoord = lightmapUV(ivec2(240));
#endif
#endif
}
#endif

#ifdef FRAGMENT_STAGE
in vec4 tint;
#ifdef HAS_UV
in vec2 uv;
#endif
#ifdef SURFACE_PASS
in vec3 viewPos;
in vec2 lmcoord;
/* RENDERTARGETS: 0,1,2,3,4,5,9 */
layout(location=0) out vec4 normalsOut;
layout(location=1) out vec4 colorOut;
layout(location=2) out vec4 materialOut;
layout(location=3) out vec2 atlasUV;
layout(location=4) out vec4 bounds;
layout(location=5) out vec4 warning;
layout(location=6) out vec2 lightUV;
#elif defined EYES || defined GLINT
/* RENDERTARGETS: 10 */
layout(location=0) out vec4 colorOut;
#else
/* RENDERTARGETS: 1 */
layout(location=0) out vec4 colorOut;
#endif
void main() {
#ifdef GLINT
    // The glint vertex format does not supply a color.
    vec4 c = texture(gtexture,uv);
#elif defined HAS_UV
    vec4 c = texture(gtexture,uv)*tint;
#else
    vec4 c = tint;
#endif
#ifdef SURFACE_PASS
    vec3 face = cross(dFdx(viewPos),dFdy(viewPos));
    vec3 n = dot(face,face)>1e-20 ? normalize(face) : vec3(0,0,1);
    if (c.a <= 0.001) discard;
    normalsOut = encodeNormal(n).xyxy;
    colorOut = vec4(srgbToLinear(c.rgb),1.0);
#ifdef TEXTURED_LIT
    materialOut = texture(specular,uv);
#else
    materialOut = vec4(0.0,0.04,0.0,254.0/255.0);
    colorOut.rgb *= c.a;
#endif
    atlasUV = vec2(-1.0,1.0);
    bounds = vec4(0);
    warning = vec4(0);
    lightUV = lmcoord;
#elif defined SKY_COLOR
    // The deferred sky reserves alpha for luminous textured discs.
    discard;
    colorOut = vec4(c.rgb,0.0);
#elif defined SKY_TEXTURE
    colorOut = c;
#elif defined BREAKING
    // DST_COLOR + SRC_COLOR makes mid-gray neutral. Preserve baked AO.
    colorOut = vec4(mix(vec3(0.5),c.rgb,c.a),1.0);
#elif defined EYES || defined GLINT
    if (c.a <= 0.001) discard;
    // Add RGB without replacing the underlying material. Keep reciprocal
    // view depth for occlusion by geometry submitted later.
    colorOut = vec4(srgbToLinear(c.rgb)*c.a,gl_FragCoord.w);
#else
    // World border and unlit textured overlays only modify scene color.
    if (c.a <= 0.001) discard;
    colorOut = vec4(srgbToLinear(c.rgb)*c.a,c.a);
#endif
}
#endif
