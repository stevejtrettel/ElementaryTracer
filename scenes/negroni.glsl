#define ROOM_COLOR vec3(0.21, 0.19, 0.16)

// Negroni, December 2020. The thick glass and the liquid share one wall.
const float radius = 1.;
const float halfHeight = 1.;
const float thickness = 0.1;
const float base = 0.3;
const float level = halfHeight / 3.;

// Round the junction between the bottom of the glass and its dimple.
float smoothMax(float a, float b, float k){
    // Outside |a-b| < k this is simply max(a,b). Inside, interpolate
    // from b to a and add a quadratic term to match the slopes.
    float h = clamp(0.5 + 0.5*(a - b)/k, 0., 1.);
    return mix(b, a, h) + k*h*(1. - h);
}

float tumbler(vec3 p, float cavity){
    float outside = cylinder(p, radius - 0.1, halfHeight) - 0.1;
    vec3 q = p + vec3(0., halfHeight - 0.7*base, 0.);
    float dimple = sphere(q, 0.8*base);
    float wall = max(outside, -cavity);
    return smoothMax(wall, -dimple, 0.2);
}

Material glass(){
    Material m = white;
    m.transmit = 1.;
    m.ior = 1.5;
    m.absorb = 0.1 * vec3(0.3, 0.05, 0.05);
    return m;
}

Material negroni(){
    // The December 30 recipe uses absorption coefficients per unit length.
    vec3 vermouth = vec3(1.) - vec3(204., 142., 105.) / 255.;
    vec3 campari = vec3(0., 1., 0.5);
    Material m = white;
    m.transmit = 1.;
    m.ior = 1.3;
    m.absorb = 2. * (vermouth + 0.25*campari);
    return m;
}

const int DRINK = 0;
const int GLASS = 1;
const int N_OBJ = 2;

float sdfOf(int id, vec3 p){
    p.y -= halfHeight + 0.1;

    // Subtract the cavity from the glass and fill it up to y = level.
    // Using the very same distance on both sides leaves no air gap.
    vec3 q = p - vec3(0., 2.*base, 0.);
    float cavity = cylinder(q, radius - thickness - 0.05, halfHeight) - 0.05;
    if(id == DRINK) return max(cavity, p.y - level);
    return tumbler(p, cavity);
}

Material materialOf(int id){
    if(id == DRINK) return negroni();
    return glass();
}
