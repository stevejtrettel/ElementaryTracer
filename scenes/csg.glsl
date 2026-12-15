#define ROOM_COLOR vec3(0.08, 0.115, 0.165)

// The same two balls, combined three ways from left to right.
const int UNION = 0;
const int INTERSECTION = 1;
const int DIFFERENCE = 2;
const int N_OBJ = 3;

const float radius = 0.88;
const vec3 offset = vec3(0.36, 0., 0.27);

float combine(int id, vec3 p){
    float a = sphere(p + offset, radius);
    float b = sphere(p - offset, radius);

    // A negative distance means the point is inside.
    if(id == UNION)        return min(a, b);  // inside either ball
    if(id == INTERSECTION) return max(a, b);  // inside both balls
    return max(a, -b);                        // inside A and outside B
}

float sdfOf(int id, vec3 p){
    // The two spheres meet in a circle. Its radius follows from Pythagoras.
    float ring = sqrt(radius*radius - dot(offset, offset));
    if(id == UNION)        return combine(id, p - vec3(-1.95, radius, 0.));
    if(id == INTERSECTION) return combine(id, p - vec3(0., ring, 0.));
    return combine(id, p - vec3(2.1, radius, 0.));
}

Material materialOf(int id){
    Material m = white;
    m.diffuse = vec3(0.87, 0.32, 0.095);
    m.gloss = 0.16;
    m.roughness = 0.12;
    return m;
}
