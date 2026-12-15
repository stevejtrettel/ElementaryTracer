#define ROOM_COLOR vec3(0.085, 0.1, 0.16)

// Measure depth down the axis from the apex. At depth h, the distance
// from the axis to a generator is h sin(angle), the sphere's radius.
const float sine = 0.45;
const float cosine = sqrt(1. - sine*sine);
const float height = 2.86;
const float offset = 0.69;

// The cutting plane has unit normal (0.6, 0.8, 0) in these coordinates.
// Tangency means |0.8 h - offset| = h sin(angle). Solve for both centers.
float dandelin(vec3 p, float h){
    return sphere(p - vec3(0., h, 0.), h*sine);
}

// Leave the front open so we can see the two points of tangency,
// the foci of the ellipse cut out by the plane.
float frame(vec3 p){
    float radius = height*sine/cosine;
    float d = torus(p.xzy - vec3(0., 0., height), radius, 0.035);
    for(int i = 0; i <= 8; i++){
        float t = PI*float(i)/8.;
        vec3 foot = vec3(radius*cos(t), height, -radius*sin(t));
        d = min(d, capsule(p, vec3(0.), foot, 0.014));
    }
    return d;
}

const int BALLS = 0;
const int SECTION = 1;
const int FRAME = 2;
const int N_OBJ = 3;
#define SCENE_SHEETS
bool isSheet(int id){ return id == SECTION; }

float sdfOf(int id, vec3 p){
    p.y = height + 0.035 - p.y;
    if(id == FRAME) return frame(p);
    if(id == BALLS){
        return min(dandelin(p, offset/(0.8 + sine)),
                   dandelin(p, offset/(0.8 - sine)));
    }

    // In a vertical cross section the cone is a pair of straight lines.
    // Keep the points of the plane on or inside those lines.
    float cone = cosine*length(p.xz) - sine*p.y;
    float plane = 0.6*p.x + 0.8*p.y - offset;
    return max(cone, abs(plane));
}

Material materialOf(int id){
    Material m = white;
    if(id == SECTION){
        m.diffuse = vec3(0.08, 0.55, 0.63);
        return m;
    }
    m.specular = id == BALLS ? vec3(1., 0.59, 0.17) : vec3(0.82, 0.88, 0.95);
    m.diffuse = m.specular;
    m.gloss = 0.83;
    m.roughness = 0.1;
    return m;
}
