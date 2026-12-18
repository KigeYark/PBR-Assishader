#version 460 core
#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
#include "/libs/Utilities.glsl"
layout(local_size_x=8,local_size_y=8) in;
const ivec3 workGroups = ivec3(16,8,1);
#ifdef RENDER_LIGHTING
layout(rgba16f) writeonly uniform image2D skyImage;
#if defined TRACE_REFLECTIONS && defined SSR_TEMPORAL
layout(rg32ui) uniform uimage2D ssrClock;

// The first sky texel carries the history retention factor in unused alpha.
float reflectionRetention(int day, int tick, float height) {
    ivec2 old = ivec2(imageLoad(ssrClock,ivec2(0)).xy);
    imageStore(ssrClock,ivec2(0),uvec4(day,tick,0,0));
    int days = day-old.x;
    if (days < 0 || days > 1) return 0.0;
    int elapsed = days*24000 + tick-old.y;
    if (elapsed < 0 || elapsed >= 20) return 0.0;
    // At sunrise and sunset the incident light changes faster.
    float halfLife = mix(5.0,20.0,smoothstep(0.0,0.2,abs(height)));
    return exp2(-float(elapsed)/halfLife);
}
#endif
// Vertical optical depths at sea level, RGB Rayleigh and grey aerosols.
const vec3 betaR = vec3(0.046,0.108,0.264);
const float betaM = 0.032;
float airMass(float mu) {
    return inversesqrt(max(mu,0.0)*max(mu,0.0)+0.0016);
}
vec3 transmission(float mu) {
    return exp(-(betaR+betaM)*airMass(mu));
}
vec3 scatter(float mu, float cosine, float elevation) {
    // Single scattering in a plane-parallel atmosphere. Integrate in
    // optical depth, with a curved-horizon approximation for long paths.
    float path = airMass(mu);
    float c2 = cosine*cosine;
    float rayleigh = 3.0*(1.0+c2)/(16.0*Pi);
    const float g = 0.76;
    float mie = (1.0-g*g)/(4.0*Pi*pow(1.0+g*g-2.0*g*cosine,1.5));
    vec3 tau = betaR+betaM;
    vec3 integral = vec3(0);
    for (int i=0;i<8;i++) {
        float t = (float(i)+0.5)/8.0;
        float lightPath = airMass(elevation+0.035*t);
        integral += exp(-tau*(path*t+lightPath*(1.0-t)));
    }
    return (betaR*rayleigh+betaM*mie)*integral*(path/8.0);
}
#endif
void main() {
#ifdef RENDER_LIGHTING
    ivec2 pixel = ivec2(gl_GlobalInvocationID.xy);
    float h = dot(normalize(sunPosition),normalize(gbufferModelView[1].xyz));
    float day = smoothstep(-0.14,0.035,h);
    float moon = smoothstep(0.0,0.16,-h)*(0.65+0.35*cos(float(moonPhase)*Pi/4.0));
    vec3 lunar = vec3(0.42,0.59,1.0)*0.055*moon;
    vec3 direct = (h>0.0 ? vec3(smoothstep(0.0,0.12,h)) : lunar)*transmission(abs(h));
    vec3 sky;
    if (pixel.y==0) {
        sky = direct*(1.0-0.8*rainStrength);
    } else {
        float mu = square(float(pixel.y-1)/62.0);
        float c = float(pixel.x)/127.0*2.0-1.0;
        sky = 10.0*(day*scatter(mu,c,h)+lunar*scatter(mu,-c,-h));
        // Long low-altitude paths preferentially extinguish blue light.
        float dusk = (1.0-smoothstep(0.0,0.25,h))*day;
        float horizon = exp(-mu*5.0);
        sky *= mix(vec3(1),vec3(1.0,0.52,0.22),dusk*horizon);
        sky += vec3(0.30,0.072,0.014)*dusk*horizon*(0.35+max(c,0.0));
        sky += vec3(0.018,0.04,0.085)*(day+0.065);
        sky = mix(sky,vec3(dot(sky,vec3(0.21,0.72,0.07))*0.65),rainStrength);
    }
    float retention = 1.0;
#if defined TRACE_REFLECTIONS && defined SSR_TEMPORAL
    if (all(equal(pixel,ivec2(0)))) retention = reflectionRetention(worldDay,worldTime,h);
#endif
    imageStore(skyImage,pixel,vec4(sky*SUNLIGHT_STRENGTH*2.0,retention));
#endif
}
