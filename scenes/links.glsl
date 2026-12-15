#define ROOM_COLOR vec3(0.11, 0.14, 0.17)

// A Hopf link made by thickening two circles of radius R into tubes of radius r.
// The circles lie in perpendicular planes meeting along a line parallel to x.
const float radius = 1.38;  // R
const float tube = 0.36;    // r
const float tilt = 1. / sqrt(2.);  // cos(45°) = sin(45°)

// Tilting the circle reduces its vertical reach to R cos(45°).
// The tube extends another r below it, so this puts the bottom at y = 0.
const float height = radius * tilt + tube;

float link(vec3 p, float side){
    // The centers are d = 2 * 0.75 apart. For 0 < d < 2R the circles link,
    // and their minimum separation is min(d, 2R - d). To keep the tubes
    // disjoint, choose 2r < d < 2R - 2r.
    p -= vec3(side * 0.75, height, 0.);

    // The standard torus lies in the xy plane. To tilt it by side * 45°
    // about x, rotate the query point by the opposite angle.
    p.yz = tilt * vec2(p.y + side*p.z, p.z - side*p.y);
    return torus(p, radius, tube);
}

Material brass(){
    Material m = white;
    m.specular = vec3(0.98, 0.65, 0.26);
    m.gloss = 1.;
    m.roughness = 0.055;
    return m;
}

Material seaGlass(){
    Material m = white;
    m.transmit = 1.;
    m.ior = 1.5;
    m.absorb = vec3(0.65, 0.045, 0.09);
    return m;
}

const int LEFT = 0;
const int RIGHT = 1;
const int N_OBJ = 2;

float sdfOf(int id, vec3 p){
    if(id == LEFT) return link(p, -1.);
    return link(p, 1.);
}

Material materialOf(int id){
    if(id == LEFT) return brass();
    return seaGlass();
}
