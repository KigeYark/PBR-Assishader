layout(r32ui) uniform uimage2D lineLayer;
#ifdef LINE_WRITE
void storeStroke(vec4 color) {
    if (color.a<=0.0) discard;
    // Positive reciprocal view depth sorts nearest first. Keep color and
    // depth in one atomic write so crossing lines cannot tear.
    uvec4 c = uvec4(round(clamp(color,0.0,1.0)*15.0));
    uint rgba = (c.r<<12u)|(c.g<<8u)|(c.b<<4u)|c.a;
    uint z = packHalf2x16(vec2(0.0,gl_FragCoord.w));
    imageAtomicMax(lineLayer,ivec2(gl_FragCoord.xy),z|rgba);
    // Preserve image side effects but suppress framebuffer/depth writes.
    discard;
}
#else
vec3 overlayLines(vec3 scene, float coverage) {
    ivec2 pixel = ivec2(gl_FragCoord.xy);
    uint v = imageLoad(lineLayer,pixel).r;
    if (v==0u) return scene;
    float z = texelFetch(depthtex1,pixel,0).r;
    float lineInv = unpackHalf2x16(v).y;
    if (lineInv < inverseViewDepth(z)) return scene;
    vec4 c = vec4((v>>12u)&15u,(v>>8u)&15u,(v>>4u)&15u,v&15u)/15.0;
    // Only the opaque depth fully occludes a stroke. Attenuate lines
    // behind the nearest translucent fragment by the remaining transmission.
    float front = texelFetch(depthtex0,pixel,0).r;
    if (lineInv < inverseViewDepth(front)) c.a *= 1.0-clamp(coverage,0.0,1.0);
    return mix(scene,c.rgb,c.a);
}
#endif
