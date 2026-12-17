in vec3 vaPosition;       // position (x, y, z)          1.17+，对于地形（terrain）来说是区块起始位置，需要配合 chunkOffset 使用
in vec4 vaColor;          // color (r, g, b, a)          1.17+
in vec2 vaUV0;            // texture (u, v)              1.17+
// in ivec2 vaUV1;        // overlay (u, v)              1.17+，在原版中的作用被 entityColor 替代，若在 Iris 中声明此属性可能导致报错
in ivec2 vaUV2;           // lightmap (u, v)             1.17+
in vec3 vaNormal;         // normal (x, y, z)            1.17+
in vec3 mc_Entity;        // xy = 方块ID, 渲染器类型       方块 ID 只用于在 block.properties 中有定义的方块
in vec2 mc_midTexCoord;   // st = midTexU, midTexV       精灵图的纹理中央UV
in vec4 at_tangent;       // xyz = 切向量, w = 手系
in vec3 at_velocity;      // 上一帧的顶点偏移量             视口坐标，仅实体和方块实体
in vec3 at_midBlock;      // 向方块中心偏移1/64m           仅方块