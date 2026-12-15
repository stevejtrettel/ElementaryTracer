#define ROOM_COLOR vec3(0.055, 0.13, 0.14)

// The first two harmonics draw three loops in the xy plane.
// The third harmonic lifts alternating strands over the crossings.
vec3 knot(float t){
    float x = sin(t) + 2.*sin(2.*t);
    float y = cos(t) - 2.*cos(2.*t);
    float z = -sin(3.*t);
    return vec3(x, y, z);
}

const float wire = 0.41;

float trefoil(vec3 p){
    const int steps = 96;

    // Every centerline point lies within sqrt(3² + 1²) of the origin.
    float bound = sphere(p, sqrt(10.) + wire);
    if(bound > 0.02) return bound;

    // A union of capsules rounds every joint of the inscribed polygon.
    float d = maxDist;
    vec3 a = knot(0.);
    for(int i = 1; i <= steps; i++){
        vec3 b = knot(2.*PI*float(i)/float(steps));
        d = min(d, capsule(p, a, b, wire));
        a = b;
    }
    return d;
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
    const float scale = 0.42;
    p /= scale;
    p.y -= 3. + wire;
    return scale * trefoil(p);
}
Material materialOf(int id){ return copper(); }
