#if SHOW_SPECULAR == 1
#define previewAtlas colortex4
#else
#define previewAtlas colortex6
#endif

vec4 atlasBackdrop() {
    vec3 color = boxBlurDirectionalColored(colortex2,uv,vec2(0,pixelSize.y),ATLAS_BLUR_RADIUS).rgb
               / float(ATLAS_BLUR_RADIUS);
    return vec4(color,1.0);
}

#if RELATIVE_ATLAS_POSITION == 1
float arrowDistance(vec2 p, vec2 dir, bool tip, float size) {
    float len = length(dir);
    if (len<0.0001) return 99.0;
    dir /= len;
    vec2 q = vec2(dot(p,dir),abs(dot(p,vec2(-dir.y,dir.x))));
    float shaft = length(q-vec2(clamp(q.x,0.0,size),0.0));
    if (!tip) return shaft;
    vec2 h = q-vec2(size,0);
    vec2 wing = vec2(-4,3);
    return min(shaft,length(h-wing*clamp(dot(h,wing)/25.0,0.0,1.0)));
}

float glyphBit(ivec2 c) {
    if (any(lessThan(c,ivec2(0))) || any(greaterThanEqual(c,ivec2(5,7)))) return 0.0;
    const int W[7] = int[7](10,21,21,21,17,17,17);
    return float((W[c.y]>>c.x)&1);
}

// Sample the upright W on a virtual integer-scale compass, then downsample.
float keyGlyph(vec2 p, vec2 axis, float scale) {
    if (length(axis)<0.0001) return 0.0;
    vec2 glyph = (p-normalize(axis)*31.0)/1.65+vec2(2.5,3.5);
    float sourceScale = ceil(scale);
    if (sourceScale==scale) return glyphBit(ivec2(floor(glyph)));
    float pitch = 1.65*sourceScale;
    vec2 pos = glyph*pitch-0.5;
    vec2 f = fract(pos);
    vec2 center = floor(pos)+0.5;
    ivec2 a = ivec2(floor(center/pitch));
    ivec2 b = ivec2(floor((center+1.0)/pitch));
    return mix(mix(glyphBit(a),glyphBit(ivec2(b.x,a.y)),f.x),
               mix(glyphBit(ivec2(a.x,b.y)),glyphBit(b),f.x),f.y);
}

void movementGuide(inout vec3 color, float width, ivec2 travel) {
    float scale = max(1.0,screenSize.y/860.0);
    vec2 p = (gl_FragCoord.xy-vec2(width*0.5,screenSize.y/3.0))/scale;
    float r = length(p);
    if (r>39.0 || all(equal(travel,ivec2(0)))) return;
    vec2 right = normalize(gbufferModelViewInverse[0].xz);
    vec2 front = vec2(right.y,-right.x);
    // Offsets increase right/down in the atlas. Weight by available travel.
    vec2 axes = vec2(travel)*vec2(1,-1);
    float w = arrowDistance(p,front*axes,true,20.0);
    float d = arrowDistance(p,right*axes,false,12.0);
    float aa = 0.8/scale;
    color = mix(color,vec3(0.025),0.72*(1.0-smoothstep(38.0,38.0+aa,r)));
    color = mix(color,vec3(1.0,0.18,0.16),1.0-smoothstep(0.85,0.85+aa,w));
    color = mix(color,vec3(1.0,0.63,0.12),1.0-smoothstep(0.42,0.42+aa,d));
    if (r>23.0) {
        color = mix(color,vec3(1.0,0.18,0.16),keyGlyph(p,front*axes,scale));
    }
    color = mix(color,vec3(1),1.0-smoothstep(1.35,1.35+aa,r));
}
#endif

// Overlay only the finished frame. Never write to reflection history.
void drawAtlasPreview(inout vec4 fragColor, bool showAlbedo) {
    const float atlasXLimit = ATLAS_X_LIMIT / 100.0;
    ivec2 texSize = textureSize(previewAtlas, 0);
    ivec2 atlasViewSize = min(
        ivec2(screenSize * vec2(atlasXLimit, 1.0)) / ATLAS_SCALE,
        texSize
    );
    float minEdge = min(atlasXLimit * screenSize.x, float(texSize.x * ATLAS_SCALE));

    if (uv.x * screenSize.x < minEdge) {
        ivec2 coord = ivec2(gl_FragCoord.xy);
        coord.y = int(screenSize.y) - coord.y;
        coord /= ATLAS_SCALE;

        ivec2 maxOffset = max(texSize - atlasViewSize, ivec2(0));
        ivec2 atlasOffset;
#if RELATIVE_ATLAS_POSITION == 1
        vec2 blockOffset = mod(cameraPosition.xz, 16.0);
        vec2 relativeOffset = mod(blockOffset + vec2(ATLAS_POSX, ATLAS_POSY), 16.0) / 16.0;
        atlasOffset = ivec2(vec2(maxOffset) * relativeOffset);
#elif RELATIVE_ATLAS_POSITION == 2
        vec3 cameraForward = normalize(mat3(gbufferModelViewInverse) * vec3(0.0, 0.0, 1.0));
        vec3 cameraRight = normalize(mat3(gbufferModelViewInverse) * vec3(-1.0, 0.0, 0.0));
        float yaw = -atan(cameraRight.x, cameraRight.z);
        float yawOffset = mod(yaw, Pi) / Pi;
        float pitch = asin(clamp(cameraForward.y, -1.0, .999999));
        float pitchOffset = (pitch / Pi + 0.5);
        vec2 relativeOffset = fract(vec2(yawOffset, pitchOffset) + vec2(ATLAS_POSX, ATLAS_POSY));
        atlasOffset = ivec2(vec2(maxOffset) * relativeOffset);
#else
        atlasOffset = ivec2(vec2(maxOffset) * vec2(ATLAS_POSX, ATLAS_POSY));
#endif
        atlasOffset = clamp(atlasOffset, ivec2(0), maxOffset);
        coord += atlasOffset;

        if (all(greaterThanEqual(coord, ivec2(0))) && all(lessThan(coord, texSize))) {
            vec4 atlasSample = texelFetch(previewAtlas, coord, 0);
            vec4 atlasColor = texelFetch(colortex3, coord, 0);
            if (atlasColor.a > 0.1) {
                // Direct atlas preview is already in display space.
                fragColor = showAlbedo ? atlasColor : atlasSample;
#if SHOW_SPECULAR == 0 && defined ATLAS_WARNING
                if (!showAlbedo) {
                    float normalLength = length(atlasSample.xy * 2.0 - 1.0);
                    if (normalLength > WARNING_LENGTH) {
                        float mixCol = remapSaturate(WARNING_LENGTH, 1.0, normalLength);
                        vec3 warningColor = mix(vec3(1.0, 1.0, 0.0), vec3(1.0, 0.0, 0.0), mixCol);
                        float pulse = FADE_SPEED > 0.0 ? warningPulse(2.0) : 1.0;
                        fragColor = vec4(mix(atlasSample.rgb, warningColor, pulse), 1.0);
                    }
                }
#endif
            } else {
                vec4 blurred = atlasBackdrop();
                fragColor = mix(blurred, vec4(0.5), 0.2);
                bool edge = false;
                for (int i = -1; i <= 1 && !edge; ++i) {
                    for (int j = -1; j <= 1; ++j) {
                        ivec2 neighbor = clamp(coord + ivec2(i, j), ivec2(0), texSize - ivec2(1));
                        if (texelFetch(colortex3, neighbor, 0).a > 0.1) {
                            edge = true;
                            break;
                        }
                    }
                }
                if (edge) fragColor.rgb += 0.1;
            }
        }
    } else if (int(gl_FragCoord.x) < minEdge + ATLAS_SCALE) {
        vec4 blurred = atlasBackdrop();
        fragColor = mix(blurred, vec4(0.5), 0.2) + 0.1;
    }
#if RELATIVE_ATLAS_POSITION == 1 && defined ATLAS_POSITION_MOV_GUIDE
    movementGuide(fragColor.rgb,minEdge,max(texSize-atlasViewSize,ivec2(0)));
#endif
    fragColor.a = 1.0;
}
