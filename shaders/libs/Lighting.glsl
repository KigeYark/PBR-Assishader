// LabPBR G stores an ID for conductors, never a scalar reflectance.
// F0 = ((n-1)^2 + k^2) / ((n+1)^2 + k^2), from shaderLABS optical constants.
bool usesMetalPreset(int id) {
#if LABPBR_F0 > 0
    return id >= 230 && id <= 237;
#else
    return false;
#endif
}

vec3 metalF0(int id, vec3 albedo) {
#if LABPBR_F0 > 0
    const vec3 preset[8] = vec3[8](
        vec3(0.531229, 0.512357, 0.495829), // 230 Iron
        vec3(0.944230, 0.776102, 0.373402), // 231 Gold
        vec3(0.912298, 0.913851, 0.919681), // 232 Aluminum
        vec3(0.555597, 0.554537, 0.554779), // 233 Chrome
        vec3(0.925952, 0.720902, 0.504154), // 234 Copper
        vec3(0.632484, 0.625937, 0.641479), // 235 Lead
        vec3(0.678849, 0.642401, 0.588410), // 236 Platinum
        vec3(0.962000, 0.949468, 0.922116)  // 237 Silver
    );
    if (usesMetalPreset(id)) return preset[id - 230];
#endif
    // Reserved IDs and generic metal use the texture color directly.
    return albedo;
}

// The correction peaks at cos(theta) = 1/7 (~81.8 degrees) and vanishes
// at both endpoints. The texture specifies F82 itself, not an F0 multiplier.
vec3 surfaceFresnel(float cosine, vec3 f0, float roughness, vec3 albedo, bool presetMetal) {
    float c = clamp(cosine, 0.0, 1.0);
    float u = 1.0 - c;
    vec3 value = roughFresnel(f0,c,roughness);
#if LABPBR_F0 == 2
    if (presetMetal) {
        const float k = 6.0 / 7.0;
        float k5 = pow5(k);
        float u5 = pow5(u);
        float weight = (7.0 / (k5 * k)) * c * u5 * u;
        value += (albedo - roughFresnel(f0,1.0/7.0,roughness)) * weight;
    }
#endif
    return clamp(value, 0.0, 1.0);
}

float porosity(float b) {
    float porosity = 0.0;
#ifdef LAB_POROSITY
    float code = round(b*255.0);
    if (code <= 64.0) porosity = code/64.0;
#endif
    return porosity;
}

float wetAmount() {
#if WET_MODE == 2
    return 1.0;
#elif WET_MODE == 1
    return rainStrength;
#else
    return 0.0;
#endif
}

vec3 filmNormal(vec3 normal, vec3 geometric, float pores) {
    return normalize(mix(geometric,normal,0.06+0.9*pores));
}

float waterF(float cosine, float roughness) {
    return roughFresnel(vec3(0.02037),cosine,roughness).x;
}

vec3 shadeSurface(vec3 normal, vec3 geometric,
                  vec3 viewDir, vec3 albedo, vec4 material,
                  float visibility, vec2 sun, vec2 lm, out vec3 response) {
#ifdef RENDER_LIGHTING
    vec3 lightDir = normalize(shadowLightPosition + vec3(0.0, 0.0, 1e-6));

    float wet = wetAmount();
#else
    vec3 lightDir = viewDir;
    float wet = 0.0;
#endif
    float pores = porosity(material.b);
    float film = wet*(1.0-0.78*pores);
    vec3 coat = vec3(0.0);
    float coatWeight = 0.0;
    float directTransmission = 1.0;
    float ambientTransmission = 1.0;
#if WET_MODE != 0 && defined RENDER_LIGHTING
    if (wet > 0.0) {
        albedo *= 1.0-0.55*pores*wet;
        vec3 top = filmNormal(normal,geometric,pores);
        float nl = saturate(dot(top,lightDir));
        float nv = saturate(dot(top,viewDir));
        // Trace the exit ray backwards by reciprocity. Both directions below
        // the film are in water, including the material half-vector.
        vec3 underL = -refract(-lightDir,top,1.0/1.333);
        vec3 underV = -refract(-viewDir,top,1.0/1.333);
        float filmWidth = 0.045+0.13*pores;
        float exitF = waterF(nv,filmWidth);
        directTransmission = mix(1.0,(1.0-waterF(nl,filmWidth))*(1.0-exitF)*step(1e-5,nl),film);
        ambientTransmission = 1.0-film*exitF;
        vec3 h = normalize(lightDir+viewDir+top*1e-6);
        float a2 = square(filmWidth);
        float d = a2 / (Pi*square(1.0+(a2-1.0)*square(saturate(dot(top,h)))));
        float g = 0.25/(mix(0.14,1.0,nv)*mix(0.14,1.0,nl));
        coatWeight = film*exitF;
        coat = film*sun.x*directLight*nl*d*g*waterF(dot(viewDir,h),filmWidth);
        lightDir = normalize(mix(lightDir,underL,film));
        viewDir = normalize(mix(viewDir,underV,film));
    }
#endif
    float ndotl = max(dot(normal, lightDir), 0.0);
    float ndotv = max(dot(normal, viewDir), 1e-4);
    vec3 halfVector = lightDir + viewDir;
    halfVector *= inversesqrt(max(dot(halfVector, halfVector), 1e-8));
    float ndoth = max(dot(normal, halfVector), 0.0);
    float vdoth = max(dot(viewDir, halfVector), 0.0);


    float roughness = max(square(1.0 - material.r), 0.045);
    float alpha = roughness * roughness;
    float alphaSquared = alpha * alpha;
    // Stable GGX near the mirror direction. Clamping the entire squared
    // denominator flattens the peak and creates a rim at the clamp radius.
    float nh2 = square(min(ndoth,1.0));
    float denominator = (1.0-nh2)+nh2*alphaSquared;
    float distribution = alphaSquared / (Pi*square(denominator));

    // AO describes visibility. Its complement increases Smith masking
    // without changing the material's GGX distribution or diffuse color.
    float geometryRoughness = roughness;
#if TXAO_MODE == 4 && TXAO > 0
    geometryRoughness = 1.0 - visibility;
#endif
    float geometryK = square(geometryRoughness + 1.0) * 0.125;
    float directK = geometryK;
#if TXAO_MODE == 4 && TXAO < 3
    directK = square(roughness + 1.0) * 0.125;
#endif
    float smith = 0.25 / (mix(directK, 1.0, ndotv) * mix(directK, 1.0, ndotl));

    int materialId = int(round(material.g * 255.0));
    bool metal = materialId >= 230;
    vec3 f0 = metal ? metalF0(materialId, albedo) : vec3(material.g);
    if (!metal && film>0.0) {
        float r = min(sqrt(material.g),0.999);
        float ior = (1.0+r)/(1.0-r);
        f0 = mix(f0,vec3(square((ior-1.333)/(ior+1.333))),film);
    }
    bool presetMetal = usesMetalPreset(materialId);
    vec3 fresnel = surfaceFresnel(vdoth, f0, roughness, albedo, presetMetal);
    vec3 specularBrdf = distribution * smith * fresnel;
    vec3 diffuseBrdf = (1.0 - fresnel) * (metal ? 0.0 : 1.0)
                     * albedo / Pi;



    vec3 envFresnel = surfaceFresnel(ndotv, f0, roughness, albedo, presetMetal);
    float masking = ndotv / mix(geometryK, 1.0, ndotv);
    // Separate local radiance from the multiplier on the next ray.
    response = ambientTransmission * envFresnel * masking;
#ifdef PREVIEW_SMITH
    // Only these two lobes use directK or geometryK. The clear coat
    // has its own geometry term, but still attenuates the base layer.
#ifdef RENDER_LIGHTING
    return directLight*directTransmission*sun.x*ndotl*specularBrdf;
#else
    return ndotl*specularBrdf;
#endif
#else
    vec3 ambient = lm.y * linearSky * AMBIENT_LIGHT_STRENGTH;
    // Both sky-only and screen-space reflections supply the specular lobe.
    ambient *= metal ? vec3(0.0) : (1.0 - envFresnel);
#if TXAO_MODE != 4 && TXAO > 0
    ambient *= visibility;
    response *= visibility;
#if TXAO == 3
    diffuseBrdf *= visibility;
    specularBrdf *= visibility;
#endif
#endif

    float emission = 0.0;
#ifdef LAB_EMISSION
    float code = round(material.a*255.0);
    if (code < 255.0) emission = code/254.0;
#endif
    float scatter = sun.y * (0.35 + 0.65*abs(dot(geometric,lightDir)));
    // With shadows disabled, the one-block approximation also receives
    // direct light. Only the unused incident fraction can scatter.
    scatter = clamp(scatter,0.0,1.0-clamp(sun.x*ndotl,0.0,1.0));
    vec3 diffuseScatter = albedo * scatter / Pi;
    response += coatWeight;
    return coat + ambientTransmission * albedo * (ambient+blockIrradiance(lm.x,visibility)+emission)
         + directLight * directTransmission *
           (sun.x * ndotl * (diffuseBrdf+specularBrdf) + diffuseScatter);
#endif
}
