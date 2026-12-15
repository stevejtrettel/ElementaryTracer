#define ROOM_COLOR vec3(0.055, 0.13, 0.14)

// Inverse stereographic projection from R³ to the unit S³.
vec4 lift(vec3 p){
    float r2 = dot(p,p);
    return vec4(2.*p, r2 - 1.) / (1. + r2);
}

vec2 multiply(vec2 a, vec2 b){
    return vec2(a.x*b.x - a.y*b.y, a.x*b.y + a.y*b.x);
}

// Pull a disk about [1:1] in CP¹ back by (z,w) → [z²:w³].
// Its center gives z² = w³. The phases wind three and two times.
float trefoil(vec3 p){
    vec4 q = lift(p);
    vec2 z = q.zw;
    vec2 w = vec2(q.y, -q.x);
    vec2 a = multiply(z,z);
    vec2 b = multiply(multiply(w,w),w);

    // Chordal distance to [1:1] is |a-b| / (√2 ‖(a,b)‖).
    const float radius = 0.24;
    float norm = length(vec4(a,b));
    float d = length(a-b) / sqrt(2.) - radius*norm;

    // On the unit ball (z²,w³) stretches distances by at most 3.
    // The two terms of d thus give a bound of 3(1 + radius).
    // Convert back through inverse stereographic projection.
    return d * sqrt(1. + dot(p,p)) / (6.*(1. + radius));
}

Material copper(){
    Material m = white;
    m.specular = vec3(0.98, 0.47, 0.25);
    m.diffuse = vec3(0.65, 0.18, 0.08);
    m.gloss = 0.9;
    m.roughness = 0.075;
    return m;
}

const int N_OBJ = 1;
float sdfOf(int id, vec3 p){
    const float scale = 0.68492248;
    p.y -= 1.73;
    return scale * trefoil(p / scale);
}

Material materialOf(int id){ return copper(); }
