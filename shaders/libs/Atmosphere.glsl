uniform sampler2D skyLUT;
vec3 directLight = texelFetch(skyLUT,ivec2(0),0).rgb;
// Sample a representative patch away from the circumsolar peak.
vec3 linearSky = texelFetch(skyLUT,ivec2(64,43),0).rgb;
vec3 skyRadiance(vec3 dir) {
    vec3 up = normalize(gbufferModelView[1].xyz);
    float mu = clamp(dot(dir,up),0.0,1.0);
    float c = clamp(dot(dir,normalize(sunPosition)),-1.0,1.0);
    vec2 st = vec2(0.5+63.5*(c+1.0),1.5+62.0*sqrt(mu));
    vec3 sky = textureLod(skyLUT,st/vec2(128,64),0.0).rgb;
    return sky+directLight*(8.0*smoothstep(0.99972,0.99983,c)*smoothstep(0.0,0.02,mu));
}

// Fade only environment light, never traced geometry or diffuse sky fill.
vec3 fadeBelowHorizon(vec3 radiance, vec3 dir) {
    float elevation = dot(dir,normalize(gbufferModelView[1].xyz));
    return radiance * mix(1.0,0.12,smoothstep(0.0,0.25,-elevation));
}
uniform sampler2D roughSkyLUT;
vec3 skyBand(vec2 uv, float band) {
    if (band<0.5) return textureLod(skyLUT,vec2(uv.x,1.5+62.0*uv.y)/vec2(128,64),0.0).rgb;
    return textureLod(roughSkyLUT,vec2(uv.x,64.0*(band-1.0)+0.5+63.0*uv.y)/vec2(128,256),0.0).rgb;
}
vec3 reflectionSky(vec3 dir, float lightVisibility, float roughness, float skyAccess) {
    float mu = clamp(dot(dir,normalize(gbufferModelView[1].xyz)),0.0,1.0);
    float c = clamp(dot(dir,normalize(sunPosition)),-1.0,1.0);
    vec2 uv = vec2(64.0+63.5*c,sqrt(mu));
    float level = clamp(roughness*4.0,0.0,4.0);
    float lo = min(floor(level),3.0);
    vec3 sky = mix(skyBand(uv,lo),skyBand(uv,lo+1.0),level-lo);
    // A shadow hides the disc, not the sky behind it. Broader lobes
    // receive more light from unoccluded directions.
    sky *= skyAccess*mix(0.65+0.35*roughness,1.0,lightVisibility);
    // The surface BRDF evaluates the light source once, in the current
    // frame. Only the scattered sky belongs in the environment history.
#ifdef REFLECTION_HORIZON_FADE
    sky = fadeBelowHorizon(sky,dir);
#endif
    return sky;
}
vec3 visibleSky(vec3 dir, vec3 moon) {
    vec3 radiance = skyRadiance(dir)+moon;
#ifdef SKY_HORIZON_FADE
    return fadeBelowHorizon(radiance,dir);
#else
    return radiance;
#endif
}
