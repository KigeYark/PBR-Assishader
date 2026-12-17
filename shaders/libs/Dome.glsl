#if SHADOW_CENTRAL_WEIGHT > 0

vec2 shadowSquareWarp(vec2 p, float a) {
    return p / mix(vec2(1.0), abs(p), a);
}
vec2 shadowSquareInverse(vec2 q, float a) {
    return q*(1.0-a)/(1.0-a*abs(q));
}
// Diagonal Jacobian dp/dq of the inverse mapping.
vec2 shadowSquareDerivative(vec2 q, float a) {
    vec2 k = 1.0-a*abs(q);
    return (1.0-a)/(k*k);
}

#else

vec2 shadowSquareWarp(vec2 p, float a) {
    return p;
}
vec2 shadowSquareInverse(vec2 q, float a) {
    return q;
}
// Diagonal Jacobian dp/dq of the inverse mapping.
vec2 shadowSquareDerivative(vec2 q, float a) {
    return vec2(1);
}

#endif