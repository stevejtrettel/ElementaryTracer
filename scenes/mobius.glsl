#define ROOM_COLOR vec3(0.155, 0.095, 0.08)

// Sweep a rounded rectangle around a circle in the xy plane.
const float radius = 1.12;
const float halfWidth = 0.44;
const float halfDepth = 0.085;

float band(vec3 p){

    // Measure angle from the bottom. Rotate the cross section by half
    // that angle. After a full circuit both coordinates change sign.
    float angle = atan(p.x, -p.y);
    float a = angle / 2.;
    // In the normal plane use radial displacement and height above xy.
    vec2 q = vec2(length(p.xy) - radius, p.z);
    q = mat2(cos(a), -sin(a), sin(a), cos(a)) * q;

    // The rectangle is invariant under q -> -q, so the seam closes.
    const float rounding = 0.035;
    vec2 d = abs(q) - vec2(halfWidth, halfDepth) + rounding;
    float outside = length(max(d, 0.));
    float inside = min(max(d.x, d.y), 0.);
    // Shorten the step because the cross section twists along the circle.
    return 0.75 * (outside + inside - rounding);
}

Material turquoise(){
    Material m = white;
    m.diffuse = vec3(0.09, 0.57, 0.72);
    m.gloss = 0.3;
    m.roughness = 0.1;
    return m;
}

const int N_OBJ = 1;
float sdfOf(int id, vec3 p){
    p.y -= radius + halfWidth;
    return band(p);
}
Material materialOf(int id){ return turquoise(); }
