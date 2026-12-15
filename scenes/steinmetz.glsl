#define ROOM_COLOR vec3(0.25, 0.215, 0.175)

// Two perpendicular cylinders. At each height their intersection is a square.
const float r = 1.22;

float steinmetz(vec3 p){
    float alongX = length(p.yz) - r;
    float alongZ = length(p.xy) - r;
    return max(alongX, alongZ);
}

Material emerald(){
    Material m = white;
    m.transmit = 1.;
    m.ior = 1.5;
    m.absorb = vec3(0.95, 0.07, 0.35);
    return m;
}

const int N_OBJ = 1;
float sdfOf(int id, vec3 p){
    p.y -= r;
    p.xz = mat2(0.8, -0.6, 0.6, 0.8) * p.xz;
    return steinmetz(p);
}
Material materialOf(int id){ return emerald(); }
