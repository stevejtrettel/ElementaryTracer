#define ROOM_COLOR vec3(0.22, 0.175, 0.12)

// A cinquefoil winds twice around the axis and five times around the tube.
vec3 cinquefoil(float t){
    float r = 1.02 + 0.31*cos(5.*t);
    return vec3(r*sin(2.*t), r*cos(2.*t), 0.31*sin(5.*t));
}

// Join consecutive samples by segments with rounded ends.
float carving(vec3 p){
    const float wire = 0.205;
    const int steps = 100;
    float bound = sphere(p, 1.33 + wire);
    if(bound > 0.02) return bound;

    vec3 a = cinquefoil(0.);
    float d = maxDist;
    for(int i = 1; i <= steps; i++){
        vec3 b = cinquefoil(2.*PI*float(i)/float(steps));
        d = min(d, capsule(p, a, b, wire));
        a = b;
    }
    return d;
}

Material jade(){
    Material m = white;
    m.diffuse = vec3(0.16, 0.56, 0.34);
    m.ior = 1.56;
    m.transmit = 0.79;
    m.roughness = 0.105;
    m.meanFreePath = 0.14;
    m.scatter = 0.8;
    m.absorb = vec3(3.2, 0.26, 0.95);
    return m;
}

const int N_OBJ = 1;
float sdfOf(int id, vec3 p){
    // The lowest sampled center is at y ≈ -1.18156. Allow for the tube.
    p.y -= 1.18156 + 0.205;
    return carving(p);
}

Material materialOf(int id){ return jade(); }
