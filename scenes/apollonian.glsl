#define ROOM_COLOR vec3(0.06, 0.09, 0.135)

// A sphere with center c and curvature b = 1/r is stored as (b*c, b).
// The enclosing sphere has negative curvature.
float ballDistance(vec3 p, vec4 s){
    // Only the positive-curvature balls are drawn.
    // Dividing |bp - bc| - 1 by b gives |p - c| - r.
    float curvature = s.w;
    vec3 scaledCenter = s.xyz;
    return (length(curvature*p - scaledCenter) - 1.) / curvature;
}

float packing(vec3 p){
    // Four unit balls at the vertices of a regular tetrahedron of edge 2.
    const float a = 1. / sqrt(2.);
    // Each center has norm √(3/2). Add one radius to enclose all four.
    const float outer = 1. + sqrt(1.5);
    float bound = sphere(p, outer);
    if(bound > 0.02) return bound;

    const vec4 seed[5] = vec4[](
        vec4( a, a, a, 1.), vec4( a,-a,-a, 1.),
        vec4(-a, a,-a, 1.), vec4(-a,-a, a, 1.),
        vec4(0., 0., 0., -1./outer)
    );

    float d = maxDist;
    for(int i = 0; i < 4; i++) d = min(d, ballDistance(p, seed[i]));

    // For five mutually tangent spheres, replace any one by the other
    // sphere tangent to the remaining four. The Soddy-Gossett relation
    // gives new = sum(other four) - old for all four coordinates.
    // The four centers sum to zero. Subtracting the old sphere twice
    // from the total gives (sum of the other four) minus the old sphere.
    vec4 total = vec4(0., 0., 0., 4. - 1./outer);
    for(int i = 0; i < 5; i++){
        vec4 first = total - 2.*seed[i];
        d = min(d, ballDistance(p, first));

        // Replacing i again would undo the move. Try each other gap.
        vec4 next = total - seed[i] + first;
        for(int j = 0; j < 5; j++){
            if(j == i) continue;
            vec4 second = next - 2.*seed[j];
            d = min(d, ballDistance(p, second));

            // A third reflection at j undoes the second.
            // Reflecting at i gives the sphere already found by j then i.
            vec4 last = next - seed[j] + second;
            for(int k = 0; k < 5; k++){
                if(k == i || k == j) continue;
                vec4 third = last - 2.*seed[k];
                d = min(d, ballDistance(p, third));
            }
        }
    }
    return d;
}

const int N_OBJ = 1;

float sdfOf(int id, vec3 p){
    // After three rounds the lowest point is at y = -2.158729.
    const float scale = 0.61;
    p /= scale;
    p.y -= 2.158729;
    p.xz = mat2(0.96, -0.28, 0.28, 0.96) * p.xz;
    return scale * packing(p);
}

Material materialOf(int id){
    Material m = white;
    m.diffuse = vec3(0.54, 0.6, 0.68);
    m.specular = vec3(0.95, 0.96, 0.98);
    m.gloss = 0.84;
    m.roughness = 0.065;
    return m;
}
