#define ROOM_COLOR vec3(0.095, 0.125, 0.155)

// Split a cube into 27 smaller cubes. Remove the center and six face centers.
// Repeat the same three square tunnels in every remaining cube.
float menger(vec3 p){
    float size = 1.14;
    float d = box(p, vec3(size));

    for(int i = 0; i < 3; i++){
        // Subtract the nearest cell center in each coordinate.
        vec3 local = mod(p + size, 2.*size) - size;
        vec3 q = abs(local);
        size /= 3.;

        // The tunnel along x removes points with |y| and |z| below size.
        float alongX = max(q.y, q.z) - size;
        float alongY = max(q.z, q.x) - size;
        float alongZ = max(q.x, q.y) - size;
        float tunnels = min(alongX, min(alongY, alongZ));
        d = max(d, -tunnels);
    }
    return d;
}

Material clay(){
    Material m = white;
    m.diffuse = vec3(0.9, 0.29, 0.1);
    m.gloss = 0.08;
    m.roughness = 0.25;
    return m;
}

const int N_OBJ = 1;
float sdfOf(int id, vec3 p){
    p.y -= 1.14;
    p.xz = mat2(0.8, -0.6, 0.6, 0.8) * p.xz;
    return menger(p);
}
Material materialOf(int id){ return clay(); }
