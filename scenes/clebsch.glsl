#define ROOM_COLOR vec3(0.12, 0.085, 0.125)

// Clebsch's diagonal cubic in the affine coordinates of the original tracer.
// Write the symmetric equation using the elementary symmetric polynomials.
float clebsch(vec3 p){
    float x = p.x, y = p.y, z = p.z;
    float s = x + y + z;
    float t = x*y + y*z + z*x;
    float u = x*y*z;
    float f = 81.*s*s*s - 432.*s*t + 864.*u + 126.*t - 9.*s + 1.;

    // Chain rule for f(s,t,u).
    vec3 gradS = vec3(1., 1., 1.);
    vec3 gradT = vec3(y+z, z+x, x+y);
    vec3 gradU = vec3(y*z, z*x, x*y);
    vec3 grad = (243.*s*s - 432.*t - 9.) * gradS
              + (126. - 432.*s) * gradT + 864. * gradU;

    // Local tangent-plane estimate. Limit the step near stationary points.
    return min(0.08, 0.65 * abs(f) / max(length(grad), 0.0001));
}

const int CUBIC = 0;
const int PLINTH = 1;
const int N_OBJ = 2;

#define SCENE_SHEETS
bool isSheet(int id){ return id == CUBIC; }

float sdfOf(int id, vec3 p){
    if(id == PLINTH) return cylinder(p - vec3(0., 0.09, 0.), 1.2, 0.065) - 0.025;
    p.y -= 1.34;
    float clip = max(sphere(p, 1.36), -p.y - 1.16);
    if(clip > 0.02) return clip;

    // Look along the threefold symmetry axis (1,1,1).
    // The camera is three units above the orbit center and ten behind it.
    p.yz = mat2(10., 3., -3., 10.) * p.yz / sqrt(109.);
    // Express p in an orthonormal basis with third axis (1,1,1)/√3.
    vec3 q = p.x * vec3(1., -1., 0.) / sqrt(2.)
           + p.y * vec3(1., 1., -2.) / sqrt(6.)
           + p.z * vec3(1.) / sqrt(3.);
    const float scale = 2.35;
    return max(clip, scale * clebsch(q / scale));
}

Material materialOf(int id){
    Material m = white;
    if(id == CUBIC){
        m.diffuse = vec3(0.22, 0.68, 0.83);
        m.gloss = 0.2;
        m.roughness = 0.08;
    }
    else{
        m.diffuse = vec3(0.07, 0.08, 0.11);
        m.gloss = 0.36;
    }
    return m;
}
