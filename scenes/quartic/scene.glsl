// A gilded quartic suspended in a glass marble.
// (x² - 1)² + (y² - 1)² + (z² - 1)² = 1.2²
// The eight corners of a cube are joined along its twelve edges.

float quartic(vec3 p){
    float f = length(p*p - 1.) - 1.2;

    // For any zero q, |q_i| <= sqrt(1 + 1.2) < 1.5. Factor the
    // difference of squares and use the reverse triangle inequality:
    // |f(p)| <= |(p-q)(p+q)| <= |p-q| (max_i |p_i| + 1.5).
    return f / (LInf_Norm(p) + 1.5);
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

// Inner objects come first. The tracer finds glass on the far side of the gold.
const int GOLD = 0;
const int GLASS = 1;
const int N_OBJ = 2;

float sdfOf(int id, vec3 p){
    const float radius = 1.42;
    p.y -= radius;
    if(id == GLASS) return sphere(p, radius);

    // Turn the cube slightly, then scale the distance back to world units.
    p.xz = mat2(0.8, -0.6, 0.6, 0.8) * p.xz;
    const float scale = 0.35;
    return scale * quartic(p / scale);
}

Material materialOf(int id){
    if(id == GOLD) return gold();
    return glass();
}
