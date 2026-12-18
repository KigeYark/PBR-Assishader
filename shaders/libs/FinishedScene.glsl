#include "/libs/LineLayer.glsl"
float getGlowingEdgeColored(sampler2D tex, vec2 sampleUv) {
    vec4 center = texture(tex, sampleUv);
    vec4 left = texture(tex, sampleUv - vec2(pixelSize.x, 0.0));
    vec4 right = texture(tex, sampleUv + vec2(pixelSize.x, 0.0));
    vec4 up = texture(tex, sampleUv - vec2(0.0, pixelSize.y));
    vec4 down = texture(tex, sampleUv + vec2(0.0, pixelSize.y));
    float total = abs(center.r - left.r)
                + abs(center.r - right.r)
                + abs(center.r - up.r)
                + abs(center.r - down.r);
    return clamp(total, 0.0, 1.0);
}

vec3 finishedScene() {
    bool showAlbedo = showAlbedoPreview();
    vec4 preview = texelFetch(colortex1, ivec2(gl_FragCoord.xy), 0);
    vec4 fragColor = vec4(preview.rgb, 1.0);
#if TXAO == 4 && !defined PREVIEW_SMITH
    return overlayLines(preview.rgb,preview.a);
#endif
    // Encode the scene once, before display-space warnings and lines.
    if (showAlbedo) {
#if defined RENDER_LIGHTING || defined PREVIEW_SMITH
        vec3 hdr = max(fragColor.rgb,vec3(0.0));
        fragColor.rgb = hdr/(1.0+hdr);
#endif
        fragColor.rgb = linearToSrgb(fragColor.rgb);
    }
#if SHOW_SPECULAR == 0
    if (!showAlbedo && (GLOWING_BLUR_RADIUS > 0 || FADE_SPEED > 0.0)) {
#if GLOWING_BLUR_RADIUS == 0
        // No blur passes: pulse only marked texels, without an outer edge.
        vec2 mark = texelFetch(colortex5, ivec2(gl_FragCoord.xy), 0).rg;
        fragColor.rgb = mix(fragColor.rgb, vec3(mark,0.0), mark.r * warningPulse(1.0));
#else
        vec4 backdrop = texelFetch(colortex2, ivec2(gl_FragCoord.xy), 0);
        float glowingEdge = getGlowingEdgeColored(colortex5, uv);
        float inside = backdrop.a;
        float outside = 1.0 - inside;
        float glowingArea = glowingEdge * outside;
        if (FADE_SPEED > 0.0) {
            glowingArea = mix(glowingArea, max(glowingEdge, inside), warningPulse(1.0));
        }

        const float blurDivisor = (GLOWING_BLUR_RADIUS + 0.5) * (GLOWING_BLUR_RADIUS + 0.5);
        vec3 glowingColor = texture(colortex5, uv).rgb / blurDivisor
                          * 2.0 * (GLOWING_BLUR_RADIUS / 2.0);
        fragColor.rgb = mix(fragColor.rgb, glowingColor, glowingArea);
#endif
    }
#endif
    return overlayLines(fragColor.rgb,preview.a);
}
