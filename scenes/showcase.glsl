#define ROOM_COLOR vec3(0.042, 0.039, 0.034)

// Inverse stereographic projection from R³ to the unit S³.
vec4 lift(vec3 p){
    float r2 = dot(p,p);
    return vec4(2.*p, r2 - 1.) / (1. + r2);
}

vec2 multiply(vec2 a, vec2 b){
    return vec2(a.x*b.x - a.y*b.y, a.x*b.y + a.y*b.x);
}

// Each point [exp(it):1] pulls back to a trefoil under [z²:w³].
// Varying t rotates the knot about its axis.
const int N_OBJ = 3;
float sdfOf(int id, vec3 p){
    const float scale = 0.73477832;
    p.y -= 1.72;
    p /= scale;

    vec4 q = lift(p);
    vec2 z = q.zw;
    vec2 w = vec2(q.y, -q.x);
    vec2 a = multiply(z,z);
    vec2 b = multiply(multiply(w,w),w);

    // Pull back a small disk about each point to thicken its fiber.
    float t = 0.65 * float(id - 1);
    vec2 phase = vec2(cos(t), sin(t));
    const float radius = 0.117;
    float d = length(a - multiply(phase,b)) / sqrt(2.) - radius * length(vec4(a,b));

    // (z²,w³) stretches distances by at most 3 on the unit ball.
    // Bound the change in d by 3(1 + radius), then account for the lift.
    return scale * d * sqrt(1. + dot(p,p)) / (6.*(1. + radius));
}

Material materialOf(int id){
    Material m = white;
    m.specular = vec3(0.55, 0.84, 0.98);
    if(id == 1) m.specular = vec3(1., 0.61, 0.19);
    if(id == 2) m.specular = vec3(0.99, 0.4, 0.24);
    m.diffuse = m.specular;
    m.gloss = 0.88;
    m.roughness = 0.065;
    return m;
}
