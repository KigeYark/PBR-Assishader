#version 460 core
#include "/libs/Uniforms.glsl"
#include "/libs/Settings.glsl"
layout(local_size_x=8,local_size_y=8) in;
const ivec3 workGroups = ivec3(16,32,1);
#ifdef RENDER_LIGHTING
uniform sampler2D skyLUT;
layout(rgba16f) writeonly uniform image2D roughSkyImage;
#endif
void main() {
#ifdef RENDER_LIGHTING
    // Four cone widths. Integrate the atmosphere only, keeping the tiny
    // solar disc analytic so no sample can turn it into a bright streak.
    ivec2 p = ivec2(gl_GlobalInvocationID.xy);
    float width = float(1+p.y/64)*0.25;
    float mu = float(p.y%64)/63.0;
    mu *= mu;
    float h = dot(normalize(sunPosition),normalize(gbufferModelView[1].xyz));
    float c = 2.0*float(p.x)/127.0-1.0;
    float r = sqrt(max(0.0,1.0-mu*mu));
    float sx = clamp((c-mu*h)/max(r,1e-5),-1.0,1.0);
    vec3 light = vec3(sx,sqrt(max(0.0,1.0-h*h-sx*sx)),h);
    vec3 dir = vec3(r,0,mu);
    vec3 tangent = vec3(mu,0,-r);
    vec3 sum = vec3(0);
    float weight = 0.0;
    for (int i=0;i<32;i++) {
        // GGX slope distribution, clipped to the reflected hemisphere.
        float u = (float(i)+0.5)/32.0;
        float a = width*width;
        float z = (1.0-u)/(1.0-u+2.0*a*a*u);
        float phi = float(i)*2.39996323;
        vec3 v = dir*z+sqrt(1.0-z*z)*(tangent*cos(phi)+vec3(0,sin(phi),0));
        if (v.z<0.0) continue;
        vec2 uv = vec2(64.0+63.5*clamp(dot(v,light),-1.0,1.0),1.5+62.0*sqrt(v.z));
        sum += z*textureLod(skyLUT,uv/vec2(128,64),0.0).rgb;
        weight += z;
    }
    imageStore(roughSkyImage,p,vec4(sum/max(weight,0.001),1));
#endif
}
