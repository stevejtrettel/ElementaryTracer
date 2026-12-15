#define ROOM_COLOR vec3(0.275, 0.275, 0.26)

// Two hollow glass boxes and a solid amber ball, separated by air.
// Taking |d| thickens a rounded cube on both sides of its surface.
float shell(vec3 p, float size){
    float d = box(p, vec3(size - 0.19)) - 0.19;
    return abs(d) - 0.065;
}

const int N_OBJ = 3;
float sdfOf(int id, vec3 p){
    p.y -= 1.255;
    if(id == 0) return sphere(p, 0.53);
    // The two rotations have opposite angles, with cos θ = 0.96.
    if(id == 1){
        p.xz = mat2(0.96, 0.28, -0.28, 0.96) * p.xz;
        return shell(p, 0.75);
    }
    p.xz = mat2(0.96, -0.28, 0.28, 0.96) * p.xz;
    return shell(p, 1.19);
}

Material glass(vec3 absorption){
    Material m = white;
    m.transmit = 1.;
    m.ior = 1.49;
    m.absorb = absorption;
    return m;
}

Material materialOf(int id){
    if(id == 0) return glass(vec3(0.03, 0.73, 3.));
    if(id == 1) return glass(vec3(0.04, 1.1, 0.55));
    return glass(vec3(1.65, 0.18, 0.04));
}
