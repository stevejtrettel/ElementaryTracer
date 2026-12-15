// Three regions share the same cylindrical cavity. The foam and beer
// use opposite sides of the very same plane so there is no air gap.
const int FOAM = 0;
const int BEER = 1;
const int GLASS = 2;
const int N_OBJ = 3;

float sdfOf(int id, vec3 p){
    float outside = cylinder(p - vec3(0., 1.35, 0.), 0.79, 1.30) - 0.05;
    float cavity = cylinder(p - vec3(0., 1.61, 0.), 0.70, 1.32) - 0.07;
    float level = p.y - 2.16;

    if(id == GLASS) return max(outside, -cavity);
    if(id == BEER) return max(cavity, level);

    // A shallow dome on the head.
    float radiusSquared = dot(p.xz, p.xz);
    float cap = p.y - 2.65 + 0.13*radiusSquared;
    float aboveBeer = max(cavity, -level);
    return max(aboveBeer, cap);
}

Material foam(){
    Material m = white;
    m.diffuse = vec3(1., 0.93, 0.76);
    m.transmit = 0.48;
    m.ior = 1.12;
    m.roughness = 0.35;
    m.meanFreePath = 0.06;
    m.scatter = 1.;
    m.absorb = vec3(0.1, 0.21, 0.6);
    return m;
}

Material beer(){
    Material m = white;
    m.transmit = 1.;
    m.ior = 1.34;
    m.absorb = vec3(0.06, 0.68, 2.8);
    return m;
}

Material glass(){
    Material m = white;
    m.transmit = 1.;
    m.ior = 1.5;
    return m;
}

Material materialOf(int id){
    if(id == FOAM) return foam();
    if(id == BEER) return beer();
    return glass();
}
