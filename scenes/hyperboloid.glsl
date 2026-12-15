#define ROOM_COLOR vec3(0.055, 0.065, 0.1)

// Join points on two circles by straight rods, twisting one end by ±120°.
// Halfway up each chord the radius is R cos(60°), independent of the rod.
const float R = 1.48;
const float height = 2.56;

vec3 rim(float t, float y){
    return vec3(R*cos(t), y, R*sin(t));
}

float ruling(vec3 p, float twist){
    const int count = 20;
    float d = maxDist;
    for(int i = 0; i < count; i++){
        float t = 2.*PI*float(i)/float(count);
        vec3 a = rim(t, 0.10);
        vec3 b = rim(t + twist, height);
        d = min(d, capsule(p, a, b, 0.031));
    }
    return d;
}

float hoops(vec3 p){
    // Swap y and z to lay the tori flat.
    float bottom = torus((p - vec3(0., 0.1, 0.)).xzy, R, 0.1);
    float top = torus((p - vec3(0., height, 0.)).xzy, R, 0.1);
    return min(bottom, top);
}

Material metal(vec3 tint){
    Material m = white;
    m.gloss = 0.88;
    m.specular = tint;
    m.diffuse = tint;
    m.roughness = 0.09;
    return m;
}

const int BRASS = 0;
const int SILVER = 1;
const int N_OBJ = 2;

float sdfOf(int id, vec3 p){
    // Every rod lies inside the same slightly enlarged cylinder.
    float bound = cylinder(p - vec3(0., 1.33, 0.), R + 0.1, 1.33);
    if(bound > 0.02) return bound;
    float angle = 2.*PI/3.;
    if(id == BRASS) return min(hoops(p), ruling(p, angle));
    return ruling(p, -angle);
}

Material materialOf(int id){
    if(id == BRASS) return metal(vec3(1., 0.61, 0.18));
    return metal(vec3(0.82, 0.89, 1.));
}
