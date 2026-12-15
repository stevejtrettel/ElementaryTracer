#define ROOM_COLOR vec3(0.18, 0.135, 0.105)

// A rounded cup with a second hollow region sealed between the two walls.
// Revolve a rectangle with rounded bottom corners about the y axis.
float vessel(vec3 p, float radius, float bottom, float top, float rounding){
    float center = (bottom + top) / 2.;
    float halfHeight = (top - bottom) / 2.;
    p.y -= center;
    return cylinder(p, radius - rounding, halfHeight - rounding) - rounding;
}

const int CREMA = 0;
const int COFFEE = 1;
const int CUP = 2;
const int SAUCER = 3;
const int N_OBJ = 4;

float sdfOf(int id, vec3 p){
    if(id == SAUCER) return vessel(p, 1.82, 0., 0.16, 0.075);
    p.y -= 0.16;

    float bowl = vessel(p, 0.86, 0.39, 2.6, 0.38);
    float level = p.y - 1.25;
    if(id == COFFEE) return max(bowl, level);
    if(id == CREMA) return max(bowl, max(-level, p.y - 1.34));

    float outside = vessel(p, 1.12, 0., 1.68, 0.24);
    // The air gap lies between two more rounded profiles.
    float outerGap = vessel(p, 1.05, 0.08, 1.56, 0.18);
    float innerGap = vessel(p, 0.93, 0.32, 2.6, 0.45);
    float air = max(outerGap, -innerGap);
    float cavities = min(bowl, air);
    return max(outside, -cavities);
}

Material glass(){
    Material m = white;
    m.ior = 1.49;
    m.transmit = 1.;
    return m;
}

Material coffee(){
    Material m = white;
    m.ior = 1.33;
    m.transmit = 1.;
    m.absorb = vec3(2.2, 5., 8.);
    return m;
}

Material glaze(vec3 color){
    Material m = white;
    m.diffuse = color;
    m.gloss = 0.15;
    m.roughness = 0.1;
    return m;
}

Material materialOf(int id){
    if(id == CUP) return glass();
    if(id == COFFEE) return coffee();
    if(id == CREMA) return glaze(vec3(0.73, 0.34, 0.10));
    return glaze(vec3(0.81, 0.84, 0.88));
}
