#define ROOM_COLOR vec3(0.08, 0.115, 0.12)

// Give the gyroid a wall thickness and trim it to a sphere.
struct Gyroid {
    float radius;
    float frequency;
    float thickness;
};

const Gyroid piece = Gyroid(1.32, 3.6, 0.018);

float sdf(vec3 p, Gyroid g){
    // Place a zero of the equation at the bottom of the sphere.
    vec3 q = g.frequency * (p + vec3(0., g.radius, 0.));
    // The nodal approximation to the gyroid is F(q) = 0, where
    // F(x,y,z) = sin(x) cos(y) + sin(y) cos(z) + sin(z) cos(x).
    float x = q.x, y = q.y, z = q.z;
    float f = sin(x)*cos(y) + sin(y)*cos(z) + sin(z)*cos(x);

    // Each partial of F has two terms bounded by 1. Scaling by frequency
    // gives |grad f| <= 2 sqrt(3) * frequency in world coordinates.
    float bound = 2. * sqrt(3.) * g.frequency;

    // By the mean value theorem, f needs at least |f| / bound distance to reach zero.
    float wall = abs(f) / bound - g.thickness;

    // Intersect two 1-Lipschitz fields. Their max is still 1-Lipschitz.
    return max(wall, sphere(p, g.radius));
}

Material porcelain(){
    Material m = white;
    m.diffuse = vec3(0.9, 0.79, 0.62);
    m.gloss = 0.12;
    m.roughness = 0.08;
    return m;
}

Material brass(){
    Material m = white;
    m.specular = vec3(1., 0.62, 0.23);
    m.gloss = 1.;
    m.roughness = 0.12;
    return m;
}

const int SCULPTURE = 0;
const int BASE = 1;
const int N_OBJ = 2;

float sdfOf(int id, vec3 p){
    // Rest the sphere on the pedestal at y = 0.08 + 0.055 + 0.025 = 0.16.
    if(id == SCULPTURE){
        return sdf(p - vec3(0., piece.radius + 0.16, 0.), piece);
    }
    // Round the edges of the pedestal.
    return cylinder(p - vec3(0., 0.08, 0.), 0.92, 0.055) - 0.025;
}

Material materialOf(int id){
    if(id == SCULPTURE) return porcelain();
    return brass();
}
