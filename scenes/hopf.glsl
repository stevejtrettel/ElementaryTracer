#define ROOM_COLOR vec3(0.055, 0.085, 0.145)

// Inverse stereographic projection from R³ to the unit S³.
vec4 lift(vec3 p){
    float r2 = dot(p,p);
    return vec4(2.*p, r2 - 1.) / (1. + r2);
}

// Regard S³ as pairs (a,b) of complex numbers.
// The Hopf map is (2a conjugate(b), |a|² - |b|²).
vec3 hopf(vec4 q){
    vec2 a = q.xy, b = q.zw;
    float realPart = a.x*b.x + a.y*b.y;
    float imaginaryPart = a.y*b.x - a.x*b.y;
    return vec3(2.*realPart, 2.*imaginaryPart, dot(a,a) - dot(b,b));
}

// Ten points on a latitude of S². Each point pulls back to a circle.
// Take small disks instead of points to give the circles thickness.
float disks(vec3 s, int parity){
    // Even and odd centers receive different metals. A chord has length ≤ 2.
    float d = 2.;
    for(int i = parity; i < 10; i += 2){
        float t = 2.*PI*float(i)/10.;
        vec3 center = vec3(0.8*cos(t), 0.8*sin(t), 0.6);
        d = min(d, distance(s, center));
    }
    return d - 0.16;
}

const int N_OBJ = 2;
float sdfOf(int id, vec3 p){
    const float scale = 0.85;
    p.y -= 1.10852;
    p /= scale;
    p.yz = mat2(0.8, -0.6, 0.6, 0.8) * p.yz;
    // Put the axis along y, then follow R³ → S³ → S².
    vec4 q = lift(p.xzy);
    vec3 s = hopf(q);
    float d = disks(s, id);

    // Hopf stretches chords by at most 2. The chord between lifts of p,q
    // is 2|p-q| / sqrt((1+|p|²)(1+|q|²)). Drop the q factor for a safe step.
    return scale * d * sqrt(1. + dot(p,p)) / 4.;
}

Material materialOf(int id){
    Material m = white;
    m.specular = id == 0 ? vec3(1., 0.61, 0.2) : vec3(0.55, 0.9, 1.);
    m.diffuse = m.specular;
    m.gloss = 0.87;
    m.roughness = 0.07;
    return m;
}
