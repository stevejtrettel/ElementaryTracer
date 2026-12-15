// Geometry

float leftBall(vec3 p){
    return sphere(p - vec3(-2.25, 1., 0.), 1.);
}

float centerBall(vec3 p){
    return sphere(p - vec3(0., 1., -0.6), 1.);
}

float rightBall(vec3 p){
    return sphere(p - vec3(2.25, 1., 0.), 1.);
}

// Materials

Material redPaint(){
    Material m = white;
    m.diffuse = vec3(0.75, 0.09, 0.035);
    return m;
}

Material gold(){
    Material m = white;
    m.specular = vec3(1., 0.766, 0.336);
    m.gloss = 1.;
    m.roughness = 0.04;
    return m;
}

Material glass(){
    Material m = white;
    m.transmit = 1.;
    m.ior = 1.5;
    m.absorb = vec3(0.6, 0.08, 0.12);
    return m;
}

// Scene — the tracer supplies the room and lights.

const int LEFT_BALL = 0;
const int CENTER_BALL = 1;
const int RIGHT_BALL = 2;
const int N_OBJ = 3;

float sdfOf(int id, vec3 p){
    if(id == LEFT_BALL) return leftBall(p);
    if(id == CENTER_BALL) return centerBall(p);
    if(id == RIGHT_BALL) return rightBall(p);
    return maxDist;
}

Material materialOf(int id){
    if(id == LEFT_BALL) return redPaint();
    if(id == CENTER_BALL) return gold();
    if(id == RIGHT_BALL) return glass();
    return white;
}
