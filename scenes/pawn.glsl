#define ROOM_COLOR vec3(0.21, 0.155, 0.12)

// A turned pawn. Every piece of the profile is a line or a circular arc.
float pawn(vec3 p){
    float foot = cylinder(p - vec3(0., 0.13, 0.), 0.75, 0.04) - 0.09;
    float step = cylinder(p - vec3(0., 0.32, 0.), 0.61, 0.07) - 0.11;

    // Revolve the (radius, height) profile. Cut away a large circle
    // to form the concave curve from the foot to the neck.
    vec2 q = vec2(length(p.xz), p.y);
    float stem = cylinder(p - vec3(0., 1., 0.), 0.66, 0.60);
    float arc = length(q - vec2(2.35, 1.52)) - 2.06;
    stem = max(stem, -arc);

    float collar = cylinder(p - vec3(0., 1.59, 0.), 0.39, 0.018) - 0.095;
    float head = sphere(p - vec3(0., 2.1, 0.), 0.52);
    float base = min(foot, step);
    float top = min(collar, head);
    return min(base, min(stem, top));
}

Material lacquer(vec3 color){
    Material m = white;
    m.diffuse = color;
    m.gloss = 0.22;
    m.roughness = 0.055;
    return m;
}

const int N_OBJ = 2;

float sdfOf(int id, vec3 p){
    if(id == 0) return pawn(p - vec3(-1., 0., 0.32));
    return pawn(p - vec3(1., 0., -0.32));
}

Material materialOf(int id){
    if(id == 0) return lacquer(vec3(0.88, 0.78, 0.60));
    return lacquer(vec3(0.045, 0.02, 0.025));
}
