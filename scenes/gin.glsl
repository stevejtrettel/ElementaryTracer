// Gin bottle from the December 30, 2020 cocktail scene.
// Work in the original coordinates, then scale the whole bottle to the room.
const float scale = 0.32;
const float wall = 0.2;
const float level = 0.2;  // Height of the liquid relative to the body center.

// Start with a smaller cylinder and round its edges outward.
float roundedCylinder(vec3 p, float radius, float halfHeight){
    const float rounding = 0.5;
    return cylinder(p, radius - rounding, halfHeight) - rounding;
}

float bottle(vec3 p){
    float body = roundedCylinder(p, 2., 2.5);
    float neck = roundedCylinder(p - vec3(0., 4.25, 0.), 0.6, 1.75);

    // Smooth minimum with a blending width of one unit at the shoulder.
    // The correction vanishes wherever the two distances differ by at least 1.
    float h = max(1. - abs(body - neck), 0.);
    float profile = min(body, neck) - 0.25*h*h;
    return max(profile, p.y - 6.);
}

Material bottleGlass(){
    Material m = white;
    m.transmit = 1.;
    m.ior = 1.5;  // January 2021 glass, distinct from the gin at 1.3.
    m.absorb = 0.25 * vec3(0.1, 0.05, 0.) / scale;
    return m;
}

Material gin(){
    Material m = white;
    m.transmit = 1.;
    m.ior = 1.3;
    m.absorb = 0.3 * vec3(0.1, 0.05, 0.) / scale;
    return m;
}

const int GIN = 0;
const int BOTTLE = 1;
const int N_OBJ = 2;

float sdfOf(int id, vec3 p){
    p /= scale;
    p.y -= 3. + wall;

    // The glass is a band around the profile. Its inner edge bounds the gin.
    float d = bottle(p);
    if(id == BOTTLE) return scale * (abs(d) - wall);
    return scale * max(d + wall, p.y - level);
}

Material materialOf(int id){
    if(id == BOTTLE) return bottleGlass();
    return gin();
}
