#define ROOM_COLOR vec3(0.115, 0.145, 0.2)

// Barth's sextic in the affine chart w = 1.
// Subtract a radial term from the product of three quadratics.
float barth(vec3 p){
    const float phi = (1. + sqrt(5.)) / 2.;
    const float tau = 2. + sqrt(5.);
    float x = p.x, y = p.y, z = p.z;
    float a = phi*phi*x*x - y*y;
    float b = phi*phi*y*y - z*z;
    float c = phi*phi*z*z - x*x;
    float r = dot(p, p) - 1.;
    float f = 4.*a*b*c - tau*r*r;

    // Only a and c depend on x. Differentiate abc by the product rule,
    // then cycle x,y,z to obtain the other two partial derivatives.
    float dx = 8.*x*(phi*phi*(b*c) - a*b);
    float dy = 8.*y*(phi*phi*(c*a) - b*c);
    float dz = 8.*z*(phi*phi*(a*b) - c*a);
    vec3 grad = vec3(dx, dy, dz) - 4.*tau*r*p;

    // Distance to the tangent plane of the linearized equation.
    // Take a fraction of the estimate, especially near the nodes.
    return min(0.12, 0.65 * abs(f) / max(length(grad), 0.0001));
}

Material gold(){
    Material m = white;
    m.specular = vec3(1., 0.62, 0.18);
    m.gloss = 0.86;
    m.diffuse = vec3(0.9, 0.42, 0.06);
    m.roughness = 0.07;
    return m;
}

Material glass(){
    Material m = white;
    m.transmit = 1.;
    m.ior = 1.5;
    return m;
}

// The gold is a sheet. Both sides are in contact with the same glass.
const int GOLD = 0;
const int GLASS = 1;
const int N_OBJ = 2;

#define SCENE_SHEETS
bool isSheet(int id){ return id == GOLD; }

float sdfOf(int id, vec3 p){
    const float radius = 1.42;
    p.y -= radius;
    if(id == GLASS) return sphere(p, radius);

    // Clip the sheet just inside the glass so the two boundaries stay distinct.
    float clip = sphere(p, radius - 0.035);
    if(clip > 0.02) return clip;

    // Smaller scales fit a larger portion of the sextic inside the marble.
    const float scale = 0.68;
    return max(clip, scale * barth(p / scale));
}

Material materialOf(int id){
    if(id == GOLD) return gold();
    return glass();
}
