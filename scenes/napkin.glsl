// Drill three different spheres until every remaining ring has height 2h.
// At axial coordinate z the annulus has area π(R² - z² - bore²) = π(h² - z²).
// The cross sections agree at every height, so all three volumes agree.
const float h = 0.62;

float napkinRing(vec3 p, float radius){
    float bore = sqrt(radius*radius - h*h);
    // Drill along the z axis, toward the viewer.
    float drill = length(p.xy) - bore;
    return max(sphere(p, radius), -drill);
}

const int N_OBJ = 3;

float standingRing(vec3 p, float x, float radius){
    return napkinRing(p - vec3(x, radius, 0.), radius);
}

float sdfOf(int id, vec3 p){
    if(id == 0) return standingRing(p, -2.20, 0.79);
    if(id == 1) return standingRing(p, -0.27, 0.98);
    return standingRing(p, 2.03, 1.16);
}

Material materialOf(int id){
    Material m = white;
    m.diffuse = vec3(0.08, 0.55, 0.54);
    m.gloss = 0.22;
    m.roughness = 0.08;
    return m;
}
