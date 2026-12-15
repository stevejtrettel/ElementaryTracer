// Edit F and press Run. For an external edit, save and reopen with Run GLSL.
// We draw F(x,y,z) = 0 inside a ball.
// Here y is vertical, so y = x² - z² gives a saddle.
float F(float x, float y, float z){
    return y - x*x + z*z;
}

// Optional room color. Uncomment for warm clay.
// #define ROOM_COLOR vec3(0.18, 0.105, 0.075)

// Approximate each partial derivative by a centered difference.
vec3 gradient(float x, float y, float z){
    const float h = 0.001;
    float dx = F(x+h,y,z) - F(x-h,y,z);
    float dy = F(x,y+h,z) - F(x,y-h,z);
    float dz = F(x,y,z+h) - F(x,y,z-h);
    return vec3(dx, dy, dz) / (2.*h);
}

// Draw a single sheet with no interior.
const int N_OBJ = 1;
#define SCENE_SHEETS
bool isSheet(int id){ return true; }

float sdfOf(int id, vec3 p){
    const float radius = 1.35;
    p.y -= radius;
    float ball = sphere(p, radius);
    if(ball > 0.02) return ball;

    // Linearize F at p. The zero plane is |F| / |grad F| away.
    // Take half that step and cap it near critical points.
    // This is an estimate. A large step can skip a thin feature.
    float value = F(p.x, p.y, p.z);
    float slope = length(gradient(p.x, p.y, p.z));
    float estimate = abs(value) / max(slope, 0.00001);
    return max(ball, min(0.08, 0.5 * estimate));
}

Material materialOf(int id){
    Material m = white;
    m.diffuse = vec3(0.09, 0.57, 0.72);
    m.gloss = 0.22;
    m.roughness = 0.12;
    return m;
}
