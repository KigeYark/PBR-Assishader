#include "/libs/Dome.glsl"
uniform sampler2D shadowtex0;
uniform sampler2D shadowtex1;
uniform sampler2D shadowcolor0;
uniform sampler2D shadowcolor1;

float scattering(float b) {
#if LAB_SSS > 0
    return max(round(255.0*b)-64.0, 0.0)/191.0;
#else
    return 0.0;
#endif
}

float transmittedSSS(float exitSSS, float entrySSS, float path) {
    float extinction = mix(18.0,1.2,0.5*(exitSSS+entrySSS));
    float t = clamp(exitSSS * exp(-path*extinction),0.0,1.0);
    // Above unity, boost transmission relative to the remaining loss.
    // The ratio tends to one without clipping bright material gradients.
    float gain = max(float(SSS_STRENGTH),0.0);
    if (gain <= 1.0) return t * gain;
    float boosted = t * gain;
    return boosted / (boosted + (1.0-t));
}

// Gather order is upper left, upper right, lower right, lower left.
float pcfTap(vec2 uv, float ref, vec2 slope, vec2 weightX, vec2 weightY) {
    vec4 depths = ref + vec4(slope.y,slope.x+slope.y,slope.x,0.0);
    vec4 weights = weightX.xyyx * weightY.yyxx;
    vec4 lit = step(depths, textureGather(shadowtex0, uv));
    if (all(equal(lit,vec4(1.0)))) return dot(weights,vec4(1.0));
    vec4 opaqueLit = step(depths, textureGather(shadowtex1, uv));
    vec4 alpha = textureGather(shadowcolor1, uv, 3);
    vec4 v = opaqueLit * mix(vec4(1.0)-alpha, vec4(1.0), lit);
    return dot(v,weights);
}

// x = direct visibility, y = diffuse light transmitted through the object.
vec2 shadowLight(vec3 position, vec3 geometric, float exitSSS) {
#ifdef CAST_SHADOWS
    vec3 world = (gbufferModelViewInverse * vec4(position,1.0)).xyz;
    float fade = smoothstep(0.87,1.0,length(world)/shadowDistance);
    if (fade >= 1.0) return vec2(1,0);
    vec3 light = (shadowModelView * vec4(world,1.0)).xyz;
    vec3 ndc = (shadowProjection * vec4(light,1.0)).xyz;
    const float shadowCentralWeight = SHADOW_CENTRAL_WEIGHT * 1e-2;
    vec2 center = shadowSquareWarp(ndc.xy,shadowCentralWeight);
    vec2 texelScale = shadowSquareDerivative(center,shadowCentralWeight);
    float scale = max(texelScale.x,texelScale.y);
    float footprint = (2.0 * shadowDistance / float(shadowMapResolution)) * scale;
    vec3 n = mat3(shadowModelView) * mat3(gbufferModelViewInverse) * geometric;
    // Shadow-space Z is aligned with the light. Bias grazing faces more.
    float grazing = 1.0 - min(abs(n.z), 1.0);
    float normalBias = footprint * (0.85 + 0.20 * grazing);
    vec3 offset = n * (sign(n.z) * normalBias);
    offset.z += 0.003 + 0.15*footprint;
    vec3 biased = ndc + mat3(shadowProjection)*offset;
    vec2 q = shadowSquareWarp(biased.xy,shadowCentralWeight);
    vec3 p = vec3(q,biased.z)*0.5+0.5;
    fade = max(fade,smoothstep(0.94,0.995,max(abs(p.x-0.5),abs(p.y-0.5))*2.0));
    if (fade>=1.0 || p.z<=0.0 || p.z>=1.0) return vec2(1,0);
    vec2 grad = n.xy*vec2(shadowProjectionInverse[0].x,shadowProjectionInverse[1].y);
    grad *= shadowSquareDerivative(q,shadowCentralWeight);
    vec2 slope = grad*(-1.0*shadowProjection[2].z*sign(n.z)
                        /(max(abs(n.z),0.04)*float(shadowMapResolution)));
    // Gather at each 2x2 footprint center. Hardware rounds subtexel UVs;
    // a gather near a boundary can otherwise disagree with fract() by a texel.
    float res = float(shadowMapResolution);
    vec2 texel = p.xy*res-0.5;
    vec2 base = floor(texel);
    vec2 f = texel-base;
    vec2 g = 1.0-f;
    // Cubic B-spline weights for offsets -1, 0, 1, 2 on each axis.
    vec2 w0 = g*g*g/6.0;
    vec2 w1 = (4.0-6.0*f*f+3.0*f*f*f)/6.0;
    vec2 w2 = (4.0-6.0*g*g+3.0*g*g*g)/6.0;
    vec2 w3 = f*f*f/6.0;
    float visibility = 0.0;
    for (int i=0;i<4;i++) {
        vec2 tile = 2.0*vec2(i&1,i>>1);
        vec2 uv = (base+tile)/res;
        float ref = p.z+dot(slope,tile-1.0-f);
        vec2 wx = (i&1)==0 ? vec2(w0.x,w1.x) : vec2(w2.x,w3.x);
        vec2 wy = i<2 ? vec2(w0.y,w1.y) : vec2(w2.y,w3.y);
        visibility += pcfTap(uv,ref,slope,wx,wy);
    }
    float scatter = 0.0;
#if LAB_SSS > 0 && !defined FORWARD_PASS
    if (exitSSS>0.0 && visibility < 1.0) {
        float entryZ = textureLod(shadowtex1,p.xy,0.0).r;
        float path = max(0.0,(ndc.z*0.5+0.5-entryZ)*2.0*abs(shadowProjectionInverse[2].z));
        float entrySSS = exitSSS;
#if LAB_SSS == 2
        entrySSS = scattering(textureLod(shadowcolor0,p.xy,0.0).b);
#endif
        // Integrate a linear extinction profile using the endpoint mean.
        scatter = transmittedSSS(exitSSS,entrySSS,path) * (1.0-visibility)
                * (1.0-textureLod(shadowcolor1,p.xy,0.0).a);
    }
#endif
    return mix(vec2(visibility,scatter),vec2(1,0),fade);
#elif LAB_SSS > 0 && !defined FORWARD_PASS
    // Without a shadow map, assume one block of homogeneous material.
    return vec2(1.0,transmittedSSS(exitSSS,exitSSS,1.0));
#else
    return vec2(1,0);
#endif
}
