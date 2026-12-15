// A warm clay room. Delete this line to restore the blue room.
#define ROOM_COLOR vec3(0.18, 0.105, 0.075)

float drilledCube(vec3 p){
    // Intersect a cube with a ball to trim the corners.
    float cube = box(p, vec3(1.12));
    float ball = sphere(p, 1.42);
    float body = max(cube, ball);

    // Distance to an axis is the length of the other two coordinates.
    const float radius = 0.69;
    float alongX = length(p.yz) - radius;
    float alongY = length(p.xz) - radius;
    float alongZ = length(p.xy) - radius;

    // Unite the three cylinders, then subtract them from the body.
    float holes = min(alongX, min(alongY, alongZ));
    return max(body, -holes);
}

const int N_OBJ = 1;
float sdfOf(int id, vec3 p){
    p.y -= 1.12;
    p.xz = mat2(0.8, -0.6, 0.6, 0.8) * p.xz;
    return drilledCube(p);
}

Material materialOf(int id){
    Material m = white;
    m.diffuse = vec3(0.32, 0.76, 0.72);
    m.gloss = 0.24;
    m.roughness = 0.08;
    return m;
}
