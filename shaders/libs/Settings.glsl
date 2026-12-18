// Preview
// Informational option; its hover text is in lang/zh_cn.lang.
#define SHOW_SPECULAR 0 // [0 1]
// #define USE_TBN
#define RENDER_MODE 1 // [0 1 2 3]
#define DEBUG_TRANSLUCENT
#define RENDER_PARTICLES

// Normal warnings
// #define SEE_THROUGH
#define WARNING_LENGTH 0.8 // [0.7 0.75 0.8 0.85 0.9 0.95]
#define GLOWING_BLUR_RADIUS 6 // [0 2 4 6 8 10 12]
#define FADE_SPEED 1.0 // [0 0.3 0.7 1.0 1.3 2.0]

// Atlas preview
// #define F1_SHOW_ATLAS
#define ATLAS_WARNING
#define ATLAS_POSITION_MOV_GUIDE
#define RELATIVE_ATLAS_POSITION 2 // [0 1 2]
#define ATLAS_SCALE 4 // [1 2 3 4 5 6]
#define ATLAS_POSX 0 // [0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1]
#define ATLAS_POSY 0 // [0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1]
#define ATLAS_X_LIMIT 50 // [30 40 50 60 70 80 90 100]
#define ATLAS_BLUR_RADIUS 8 // [4 8 12]

// Lighting and sky
#define RENDER_LIGHTING
#define LOCAL_SKYLIGHT
#define BLOCK_LIGHT_STRENGTH 1.0 // [0.0 0.5 1.0 2.0 4.0]
#define FIX_BACKFACING_NORMALS
#define SKY_HORIZON_FADE
#define WET_MODE 1 // [0 1 2]
#define AMBIENT_LIGHT_STRENGTH 0.3 // [0.1 0.2 0.3 0.4 0.5]
#define SUNLIGHT_STRENGTH 2.0 // [0.0 0.5 1.0 1.5 2.0 2.5 3.0 3.5 4.0]
const float sunPathRotation = -15; // [-60 -45 -30 -15 0 15 30 45 60]

// LabPBR materials
#define LAB_EMISSION
#define LAB_POROSITY
#define LAB_SSS 2 // [0 1 2]
#define SSS_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5 1.75 2.0 2.5 3.0 3.5 4.0]
#define LABPBR_F0 2 // [0 1 2]

// Shadows
#define CAST_SHADOWS
const int shadowMapResolution = 2048; // [1024 2048 4096 8192]
const float shadowDistance = 64; // [16 24 32 64 80 96 112 128]
#define SHADOW_CENTRAL_WEIGHT 90 // [0 30 70 80 90 95]

// Screen-space reflections
#define SSR 0 // [0 1 2]
#define SSR_TEMPORAL
#define REFLECTION_HORIZON_FADE
#define SSR_STRENGTH 1.0 // [0.25 0.5 0.75 1.0 1.25 1.5]
#define SSR_ROUGHNESS 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5]
#define SSR_STEPS 16 // [8 16 24 32 48 64 96 128]
#define SSR_BOUNCES 0 // [-1 0 1 2 3 4 5 6]

// Texture ambient occlusion
#define TXAO 0 // [0 1 2 3 4]
#define TXAO_STRENGTH 1.0 // [0.0 0.2 0.4 0.6 0.8 1.0]
// 0 baked, 1 sampled height, 2 atlas integration, 3 per-pixel integration, 4 Smith masking
#define TXAO_MODE 0 // [0 1 2 3 4]
// #define ENTITY_HBTXAO

// Height sampling
// #define HBTXAO_SCALE_DEPTH
#define HBTXAO_DEPTH 16 // [4 8 12 16 20 24 32]
#define HBTXAO_SAMPLE 4 // [1 2 4 6 8 12 16]
#define HBTXAO_STEP 4 // [1 2 3 4 6 8 12 16 24 32]
#define HBTXAO_SMOOTHNESS_INFLUENCE 1.0 // [0.0 0.2 0.4 0.6 0.8 1.0]

// Height slope correction
#define HBTXAO_NORMAL_SLOPE
#define HBTXAO_SLOPE_CLAMP
#define HBTXAO_SLOPE_STRENGTH_LOW 1.0 // [0.0 0.25 0.5 0.75 1.0]
#define HBTXAO_SLOPE_STRENGTH_HIGH 0.0 // [0.0 0.25 0.5 0.75 1.0]
#define HBTXAO_SLOPE_STRENGTH_CURVE 1.0 // [0.25 0.5 1.0 2.0 4.0]

// Derived feature flags
#if TXAO == 4 && TXAO_MODE == 4
#define PREVIEW_SMITH
#endif
#if (TXAO_MODE >= 1 && TXAO_MODE <= 3) && (TXAO == 4 || (TXAO > 0 && defined(RENDER_LIGHTING) && RENDER_MODE != 0))
#define NEED_SPRITE_BOUNDS
#if TXAO_MODE == 2
#define AO_ATLAS
#endif
#endif
#if SSR > 0
#if defined RENDER_LIGHTING && (defined(PREVIEW_SMITH) || (TXAO != 4 && RENDER_MODE != 0))
#define TRACE_REFLECTIONS
#if SSR > 1 && !defined PREVIEW_SMITH
#define TRACE_TRANSLUCENT
#endif
#endif
#endif

// Keep these options discoverable by Iris.
#ifdef ATLAS_POSITION_MOV_GUIDE
#endif
#ifdef ATLAS_WARNING
#endif

// Iris render targets
const vec4 shadowcolor0ClearColor = vec4(0.0,0.0,0.0,0.0);
const vec4 shadowcolor1ClearColor = vec4(0.0,0.0,0.0,0.0);
// Only covered geometry reads UVs/bounds, and always writes both.
const bool colortex10Clear = true;
const vec4 colortex10ClearColor = vec4(0.0,0.0,0.0,0.0);
/*
const int colortex10Format = RGBA16F;
*/
const bool colortex6Clear = false;
const bool colortex7Clear = false;
const bool colortex3Clear = false;
const bool colortex4Clear = false;
const vec4 colortex0ClearColor = vec4(0.0,0.0,0.0,0.0);
const vec4 colortex1ClearColor = vec4(1.0,1.0,1.0,0.0);
const vec4 colortex2ClearColor = vec4(0.0,0.0,0.0,0.0);
const vec4 colortex5ClearColor = vec4(0.0,0.0,0.0,0.0);
/*
const int colortex0Format = RGBA16F;
const int colortex1Format = RGBA16F;
const int colortex2Format = RGBA8;
const int colortex3Format = RG32F;
const int colortex4Format = RGBA16;
const int colortex5Format = RG16F;
const int colortex6Format = RG32UI;
*/
#if defined TRACE_REFLECTIONS && defined SSR_TEMPORAL
/*
const int colortex7Format = RGBA32F;
*/
#else
/*
const int colortex7Format = RGBA16F;
*/
#endif
/*
const int colortex9Format = RG16;
const int colortex8Format = RGBA16F;
*/
const bool colortex8Clear = false;

#if defined DEFERRED_SHADER || defined COMPOSITE_SHADER || defined FINAL_SHADER || defined LOCAL_TEXTURE_AO || defined FORWARD_PASS
const int noiseTextureResolution = 128;
#endif
