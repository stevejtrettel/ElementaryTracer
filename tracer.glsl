#version 300 es
precision highp float;
precision highp int;

// Elementary path tracer. Read top to bottom to follow one light path:
//   1. Random numbers      5. Room and lamps
//   2. Rays and camera     6. Sphere tracing and surface lookup
//   3. Materials & paths   7. Medium attenuation and Russian roulette
//   4. Shapes and scene    8. Subsurface walk and surface scattering
//                          9. Path loop and pixel average

uniform highp sampler2D previousImage;
uniform float sampleNumber;
uniform vec2 resolution;
uniform mat3 facing;
uniform vec3 location;
uniform float aperture, focalLength, fov;

const float PI = 3.14159265;
const float maxDist = 100.;     // farthest distance a ray will travel (also used by scenes)

// 1. Random numbers ---------------------------------------------------

// Each pixel gets an independent PCG random stream for every sample.
// Jarzynski & Olano, "Hash Functions for GPU Rendering" (2020).
uint seed;

uint pcgStep(uint state){
    return state * 747796405u + 2891336453u;
}

uint pcgOutput(uint state){
    uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}

uint pcgHash(uint value){
    return pcgOutput(pcgStep(value));
}

void initRandom(vec2 pixel, float frame){
    uint pixelHash = pcgHash(uint(pixel.x) + pcgHash(uint(pixel.y)));
    seed = pcgHash(pixelHash ^ pcgHash(uint(frame) + 0x632be5abu));
}

// Top 24 bits fit exactly in a float; divide by 2^24 to get a uniform value in [0, 1).
float randomFloat(){
    seed = pcgStep(seed);
    return float(pcgOutput(seed) >> 8u) * (1. / 16777216.);
}

vec2 randomVec2(){
    return vec2(randomFloat(), randomFloat());
}

// Archimedes' hat-box theorem: uniform height z and azimuth give uniform area on the sphere.
vec3 randomUnitVec3(){
    vec2 u = randomVec2();
    float z = 2.*u.x - 1.;
    float angle = 2.*PI*u.y;
    float radius = sqrt(1. - z*z);
    return vec3(radius*cos(angle), radius*sin(angle), z);
}

// Invert the exponential CDF; clamp away from zero so log stays finite.
float randomExponential(float mean){
    return -mean * log(max(1. - randomFloat(), 1e-30));
}

// 2. Rays and camera --------------------------------------------------

struct Ray{
    vec3 pos;   // current point on the ray
    vec3 dir;   // unit direction
};

// Advance the ray forward by distance t.
void flow(inout Ray ray, float t){
    ray.pos += t*ray.dir;
}

// Thin-lens camera looking down -z; fov is measured across the image width.
Ray cameraRay(vec2 pixel){
    // Jitter inside the pixel for antialiasing and map to film coordinates.
    pixel += randomVec2() - 0.5;
    vec2 film = (pixel / resolution)*2. - 1.;
    film.y /= resolution.x / resolution.y;

    // Aim through the film point to the plane in sharp focus at z = -focalLength.
    vec3 direction = normalize(vec3(film, -1. / tan(radians(fov*0.5))));
    vec3 target = direction * (max(focalLength, 1e-4) / -direction.z);

    // Sample the circular lens uniformly (sqrt corrects for area); zero aperture is a pinhole.
    vec2 u = randomVec2();
    float theta = 2.*PI*u.x;
    float radius = aperture * sqrt(u.y);
    vec3 origin = vec3(radius*cos(theta), radius*sin(theta), 0.);

    // Transform origin and direction from camera space to world space.
    return Ray(facing*origin + location, facing*normalize(target - origin));
}

// 3. Materials, hits, and paths ---------------------------------------

struct Material{
    // Surface
    vec3 diffuse;         // tint of diffuse and transmitted rays
    vec3 specular;        // tint of reflections
    vec3 emit;            // light emitted by the surface
    float roughness;      // blur of reflected and refracted directions (0 = sharp)
    float gloss;          // minimum reflectance (0 = Fresnel alone, 1 = pure mirror/metal)
    float transmit;       // fraction of unreflected light that crosses into the next medium

    // Interior
    float ior;            // index of refraction
    vec3 absorb;          // Beer-Lambert absorption per unit length
    vec3 volumeEmit;      // light emitted per unit length inside the medium
    float meanFreePath;   // average distance between internal scatters (0 disables scattering)
    float scatter;        // how strongly each internal scatter turns the ray (1 = isotropic)
};

// Matte white surface with a clear interior; scenes start from this and tweak fields.
const Material white = Material(
    vec3(1), vec3(1), vec3(0), 0., 0., 0.,
    1., vec3(0), vec3(0), 0., 1.
);

// Open air outside all solids (ior = 1, zero absorption and scattering).
const Material AIR = white;

const int ID_NONE = -1;

// A hit records a boundary between two regions; front is always the side we came from.
struct Hit{
    int objectID;         // ID_NONE if no surface claimed the landing
    Material material;
    vec3 normal;          // unit normal pointing back toward the incoming ray

    int frontID;          // reflection stays in this region
    int backID;           // transmission crosses into this region
};

struct Path{
    Ray ray;
    vec3 radiance;        // light collected along the path so far
    vec3 throughput;      // weight applied to light found farther along the path

    Material medium;      // interior properties of the current region
    int region;           // object containing the ray, or ID_NONE for open air

    Hit hit;
    bool keepGoing;       // becomes false when the ray escapes, dies in roulette, or gets trapped
};

Path initializePath(Ray ray){
    Path path;
    path.ray = ray;
    path.radiance = vec3(0.);
    path.throughput = vec3(1.);
    path.medium = AIR;
    path.region = ID_NONE;
    path.hit = Hit(ID_NONE, AIR, vec3(0.), ID_NONE, ID_NONE);
    path.keepGoing = true;
    return path;
}

// 4. Built-in SDFs and scene ------------------------------------------
// Signed distances in local coordinates: negative inside, zero on the boundary, positive outside.

float sphere(vec3 p, float radius){
    return length(p) - radius;
}

// Ring in the xy plane with its symmetry axis along z.
float torus(vec3 p, float majorRadius, float minorRadius){
    vec2 profile = vec2(length(p.xy) - majorRadius, p.z);
    return length(profile) - minorRadius;
}

// Axis-aligned box centered at the origin with half-widths halfSize.
float box(vec3 p, vec3 halfSize){
    vec3 q = abs(p) - halfSize;
    return length(max(q, 0.)) + min(max(q.x, max(q.y, q.z)), 0.);
}

// Capped cylinder along the y axis.
float cylinder(vec3 p, float radius, float halfHeight){
    vec2 q = vec2(length(p.xz) - radius, abs(p.y) - halfHeight);
    return length(max(q, 0.)) + min(max(q.x, q.y), 0.);
}

// Distance to the closest point on the segment from a to b, minus radius.
float capsule(vec3 p, vec3 a, vec3 b, float radius){
    vec3 ab = b - a;
    float lengthSquared = dot(ab, ab);
    if(lengthSquared == 0.) return sphere(p - a, radius);
    float t = clamp(dot(p - a, ab) / lengthSquared, 0., 1.);
    return sphere(p - a - t*ab, radius);
}

// Half-space bounded by a plane through the origin (negative side is inside).
float plane(vec3 p, vec3 unitNormal){
    return dot(p, unitNormal);
}

// The viewer replaces the line below with the active scene's GLSL file.
#pragma scene

// Scenes with zero-thickness two-sided surfaces define SCENE_SHEETS and isSheet(id).
#ifndef SCENE_SHEETS
bool isSheet(int id){ return false; }
#endif

// Cached SDF values for one point, ordered inner to outer so the first match wins.
float gSDF[N_OBJ];

void sdfAll(vec3 p){
    for(int i = 0; i < N_OBJ; i++) gSDF[i] = sdfOf(i, p);
}

// Unsigned distance to the nearest object boundary (works both inside and outside solids).
float sdfScene(vec3 p){
    float gap = maxDist;
    for(int i = 0; i < N_OBJ; i++) gap = min(gap, abs(sdfOf(i, p)));
    return gap;
}

Material mediumOf(int id){
    if(id == ID_NONE) return AIR;
    return materialOf(id);
}

// 5. Matte room and spherical lamps -----------------------------------
// The floor lies at y = 0. A camera outside the room sees through the nearest wall.

const vec3 roomCenter = vec3(0., 6., 3.);
const vec3 roomHalf = vec3(10., 6., 11.);
#ifndef ROOM_COLOR
#define ROOM_COLOR (0.15 * vec3(171, 203, 240) / 255.)
#endif

struct Lamp{
    vec3 center;
    float radius;
    vec3 emission;
};

const Lamp lamps[] = Lamp[](
    Lamp(vec3(-4., 6.,  3.), 2.0, 9. * vec3(1., 0.89, 0.76)),   // warm key light
    Lamp(vec3( 5., 8., -3.), 1.7, 9. * vec3(0.6, 0.8, 1.))      // cool rim light
);

// Analytic ray-box slab test returning the exit wall so an outside camera looks in.
float roomTrace(Ray ray, vec3 center, vec3 halfSize){
    vec3 o = ray.pos - center;
    vec3 t0 = (-halfSize - o) / ray.dir;
    vec3 t1 = ( halfSize - o) / ray.dir;
    vec3 tFar = max(t0, t1);
    vec3 tNear = min(t0, t1);
    float exit = min(tFar.x, min(tFar.y, tFar.z));
    float enter = max(tNear.x, max(tNear.y, tNear.z));
    if(exit < 0. || enter > exit) return maxDist;
    return min(exit, maxDist);
}

// Outward unit normal of the axis-aligned box face closest to p.
vec3 boxNormal(vec3 p, vec3 halfSize){
    vec3 d = abs(p) - halfSize;
    if(d.y >= d.x && d.y >= d.z) return vec3(0., sign(p.y), 0.);
    if(d.x >= d.z) return vec3(sign(p.x), 0., 0.);
    return vec3(0., 0., sign(p.z));
}

// Analytic ray-sphere intersection; returns the nearest positive root (works inside too).
float ballTrace(Ray ray, vec3 center, float radius){
    vec3 oc = ray.pos - center;
    float b = dot(oc, ray.dir);
    float c = dot(oc, oc) - radius*radius;
    float disc = b*b - c;
    if(disc < 0.) return maxDist;

    float s = sqrt(disc);
    float t = -b - s;
    if(t < 0.) t = -b + s;
    if(t < 0.) return maxDist;
    return min(t, maxDist);
}

// Environment IDs follow the scene's object IDs: ROOM first, then each lamp.
const int ROOM = N_OBJ;

float traceRoom(Ray ray, out int id){
    float stop = roomTrace(ray, roomCenter, roomHalf);
    id = ROOM;
    for(int i = 0; i < lamps.length(); i++){
        float t = ballTrace(ray, lamps[i].center, lamps[i].radius);
        if(t < stop){
            stop = t;
            id = ROOM + 1 + i;
        }
    }
    return stop;
}

void landOnEnvironment(inout Path path, float dist, int id){
    flow(path.ray, dist);
    vec3 p = path.ray.pos;
    vec3 n;
    Material material;
    if(id == ROOM){
        n = -boxNormal(p - roomCenter, roomHalf);   // room faces inward
        material = white;
        material.diffuse = ROOM_COLOR;
    }
    else{
        Lamp lamp = lamps[id - ROOM - 1];
        n = normalize(p - lamp.center);
        material = Material(
            vec3(0), vec3(0), lamp.emission, 0., 0., 0.,
            1., vec3(0), vec3(0), 0., 1.
        );
    }
    if(dot(n, path.ray.dir) > 0.) n = -n;
    path.hit = Hit(id, material, n, path.region, path.region);
}

// 6. Sphere tracing and surface lookup --------------------------------

const float EPSILON = 0.001;            // distance threshold for hitting a surface
const float NORMAL_EPS = 0.0002;        // finite-difference step for surface normals
const float HIT_TOLERANCE = 3.*EPSILON; // covers hit threshold, incoming backoff, and roundoff
const int MAX_MARCH_STEPS = 2000;

// Sphere trace the scene SDF, stopping early once we reach the room or a lamp.
float raymarch(Ray ray, float stopDist){
    float t = 0.;
    for(int i = 0; i < MAX_MARCH_STEPS; i++){
        float d = sdfScene(ray.pos);
        if(d < EPSILON) return min(t + d, stopDist);
        if(t + d >= stopDist) return stopDist;
        t += d;
        flow(ray, d);
    }
    return stopDist;
}

// Estimate the SDF gradient with 4 corners of a regular tetrahedron (0.5773 ~ 1/sqrt(3)).
vec3 normalOf(int id, vec3 p, vec3 fallback){
    vec2 k = vec2(1., -1.) * 0.5773;
    vec3 g =
        k.xyy * sdfOf(id, p + k.xyy*NORMAL_EPS) +
        k.yyx * sdfOf(id, p + k.yyx*NORMAL_EPS) +
        k.yxy * sdfOf(id, p + k.yxy*NORMAL_EPS) +
        k.xxx * sdfOf(id, p + k.xxx*NORMAL_EPS);
    // Guard singular points where the gradient vanishes so normals never become NaN.
    return dot(g, g) > 0. ? normalize(g) : fallback;
}

// Return the innermost solid containing p, or ID_NONE for open air.
int regionAt(vec3 p){
    sdfAll(p);
    for(int i = 0; i < N_OBJ; i++){
        if(!isSheet(i) && gSDF[i] < 0.) return i;
    }
    return ID_NONE;
}

// Both helpers below read from gSDF populated by readSurface.
int surfaceID(){
    for(int i = 0; i < N_OBJ; i++){
        if(abs(gSDF[i]) < HIT_TOLERANCE) return i;
    }
    return ID_NONE;
}

int otherRegion(int id){
    // A shared wall with a higher-ID solid takes priority over an enclosing solid.
    if(!isSheet(id)){
        for(int i = id + 1; i < N_OBJ; i++){
            if(!isSheet(i) && abs(gSDF[i]) < HIT_TOLERANCE) return i;
        }
    }

    // Otherwise use the innermost enclosing solid, or open air.
    for(int i = 0; i < N_OBJ; i++){
        if(i != id && !isSheet(i) && gSDF[i] < -HIT_TOLERANCE) return i;
    }
    return ID_NONE;
}

void readSurface(inout Path path, vec3 p){
    sdfAll(p);
    int id = surfaceID();
    path.hit.objectID = id;
    if(id == ID_NONE) return;

    int other = otherRegion(id);
    vec3 n = normalOf(id, p, -path.ray.dir);
    bool leaving = dot(path.ray.dir, n) > 0.;

    path.hit.material = materialOf(id);
    path.hit.normal = leaving ? -n : n;

    // Zero-thickness sheets have no interior: the surrounding medium touches both faces.
    int inside = isSheet(id) ? other : id;
    path.hit.frontID = leaving ? inside : other;
    path.hit.backID = leaving ? other : inside;
}

// Read the surface slightly on the incoming side, then advance onto the surface.
void landOnSurface(inout Path path, float dist, float backoff){
    vec3 nearSide = path.ray.pos + max(0., dist - backoff)*path.ray.dir;
    readSurface(path, nearSide);
    flow(path.ray, dist);
}

// 7. Medium attenuation and Russian roulette --------------------------

// Blend two unit directions linearly and renormalize onto the unit sphere.
vec3 blurDirection(vec3 dir, vec3 randomDir, float amount){
    vec3 blended = mix(dir, randomDir, amount);
    return dot(blended, blended) > 0. ? normalize(blended) : dir;
}

// Integrate emit * exp(-absorb * t) from t = 0 to dist along a uniform segment.
vec3 volumeEmission(vec3 emit, vec3 absorb, float dist){
    vec3 x = absorb * dist;     // optical depth
    const vec3 threshold = vec3(0.001);

    // For tiny x, 1 - exp(-x) suffers cancellation; use the Taylor approximation 1 - x/2.
    vec3 taylor = 1. - 0.5*x;
    vec3 exact = (1. - exp(-x)) / max(x, threshold);
    return emit * dist * mix(taylor, exact, greaterThanEqual(x, threshold));
}

void applyMedium(inout Path path, float dist){
    vec3 emit = path.medium.volumeEmit;
    vec3 absorb = path.medium.absorb;

    if(emit != vec3(0.)){
        path.radiance += path.throughput * volumeEmission(emit, absorb, dist);
    }
    path.throughput *= exp(-absorb * dist);     // Beer-Lambert attenuation
}

void emitFromSurface(inout Path path){
    if(path.hit.objectID != ID_NONE){
        path.radiance += path.throughput * path.hit.material.emit;
    }
}

// Russian roulette ends dim paths early and divides survivors by p to keep the average exact.
void roulette(inout Path path, float scale){
    float brightest = max(path.throughput.r, max(path.throughput.g, path.throughput.b));
    float p = scale * min(brightest, 1.);

    // randomFloat() is in [0, 1), so p = 0 always terminates the path.
    if(randomFloat() >= p){
        path.keepGoing = false;
        return;
    }
    path.throughput /= p;
}

// 8. Subsurface walk and surface scattering ---------------------------

// Bisect a flight that starts inside (sdf < 0) and ends outside (sdf >= 0) to find the wall.
float distanceToBoundary(Ray ray, float dist, int region){
    float a = 0.;
    float b = dist;
    for(int i = 0; i < 16; i++){
        float mid = 0.5*(a + b);
        vec3 p = ray.pos + mid*ray.dir;
        if(sdfOf(region, p) < 0.) a = mid;
        else b = mid;
    }
    return a;
}

// Random walk inside a scattering solid (jade, wax, foam) until the ray exits or dies.
// Elementary simplification: testing only the endpoint ignores thin exterior gaps or nested objects.
void mediumWalk(inout Path path){
    Material medium = path.medium;

    for(int i = 0; i < 1000; i++){
        float dist = randomExponential(medium.meanFreePath);
        vec3 next = path.ray.pos + dist*path.ray.dir;

        // Advance to the next scattering particle, or stop at the boundary if it comes first.
        bool hitSurface = sdfOf(path.region, next) >= 0.;
        if(hitSurface) dist = distanceToBoundary(path.ray, dist, path.region);

        applyMedium(path, dist);
        if(hitSurface){
            landOnSurface(path, dist, 0.5*EPSILON);
            return;
        }

        path.ray.pos = next;
        roulette(path, 1.);
        if(!path.keepGoing) return;

        path.ray.dir = blurDirection(path.ray.dir, randomUnitVec3(), medium.scatter);
    }

    // Safety cap for a ray trapped inside a very dense scatterer.
    path.keepGoing = false;
}

// Schlick's Fresnel approximation (angle on the lower-index side) raised by gloss.
float reflectChance(float ratio, float cosine, float gloss){
    if(ratio == 1. && gloss == 0.) return 0.;

    float r = (ratio - 1.) / (ratio + 1.);
    float r0 = r*r;
    float fresnel = r0 + (1. - r0)*pow(1. - cosine, 5.);
    return gloss + (1. - gloss)*fresnel;
}

// Choose reflection, transmission, or diffuse bounce; probabilities already weight each outcome.
void scatter(inout Path path, float survivalScale){
    // If no surface claimed a grazing near-hit, nudge past it and keep going.
    if(path.hit.objectID == ID_NONE){
        roulette(path, survivalScale);
        if(path.keepGoing) flow(path.ray, 10.*EPSILON);
        return;
    }

    Material surface = path.hit.material;
    vec3 n = path.hit.normal;

    // Snell's law: compute the transmitted angle once for both Fresnel and refraction.
    float ratio = mediumOf(path.hit.frontID).ior / mediumOf(path.hit.backID).ior;
    float cosI = clamp(-dot(path.ray.dir, n), 0., 1.);
    float sinT2 = ratio*ratio*(1. - cosI*cosI);
    bool totalInternalReflection = sinT2 > 1.;
    float cosT = totalInternalReflection ? 0. : sqrt(1. - sinT2);

    // Evaluate Fresnel on the lower-index side; beyond the critical angle all light reflects.
    float cosine = ratio > 1. ? cosT : cosI;
    float probSpecular = totalInternalReflection ? 1. : reflectChance(ratio, cosine, surface.gloss);
    float probTransmit = (1. - probSpecular)*surface.transmit;

    // Pick one bounce event and apply its color weight before Russian roulette.
    float draw = randomFloat();
    bool specular = draw < probSpecular;
    bool transmit = !specular && draw < probSpecular + probTransmit;

    // Adding a uniform unit vector to the normal produces a cosine-weighted hemisphere.
    vec3 diffuseVec = n + randomUnitVec3();
    vec3 diffuseDir = dot(diffuseVec, diffuseVec) > 1e-8 ? normalize(diffuseVec) : n;

    if(specular){
        // Grazing reflections whiten toward 1, matching Schlick's curve for metals.
        path.throughput *= mix(surface.specular, vec3(1.), pow(1. - cosI, 5.));
    }
    else{
        path.throughput *= surface.diffuse;
    }

    roulette(path, survivalScale);
    if(!path.keepGoing) return;

    // Push along the normal to clear the surface cleanly even at grazing angles.
    vec3 outward = transmit ? -n : n;
    vec3 origin = path.ray.pos + 5.*EPSILON*outward;

    // Blending toward diffuseDir guarantees rough reflections and refractions stay on the right side.
    vec3 dir;
    if(specular){
        vec3 mirror = reflect(path.ray.dir, n);
        dir = blurDirection(mirror, diffuseDir, surface.roughness);
    }
    else if(transmit){
        vec3 refracted = ratio*path.ray.dir + (ratio*cosI - cosT)*n;
        dir = blurDirection(refracted, -diffuseDir, surface.roughness);
    }
    else{
        dir = diffuseDir;
    }

    // Only transmission crosses into the region on the other side of the boundary.
    path.region = transmit ? path.hit.backID : path.hit.frontID;
    path.medium = mediumOf(path.region);
    path.ray = Ray(origin, dir);
}

// 9. Path loop and pixel average --------------------------------------

void stepForward(inout Path path){
    if(path.region != ID_NONE && path.medium.meanFreePath > 0.){
        mediumWalk(path);
        return;
    }

    // Find the closest room/lamp hit, then march subject SDFs only up to that distance.
    int environment;
    float roomDist = traceRoom(path.ray, environment);
    float dist = raymarch(path.ray, roomDist);
    applyMedium(path, dist);

    if(dist >= maxDist){
        path.keepGoing = false;     // escaped outside the room; no background light
        return;
    }
    if(dist < roomDist) landOnSurface(path, dist, EPSILON);
    else landOnEnvironment(path, dist, environment);
}

const int MAX_BOUNCES = 50;
const int RR_TAIL_LEN = 12;     // extra tail bounces with lowered survival reduce cutoff bias
const float RR_TAIL = 0.75;

vec3 pathTrace(Path path){
    for(int bounce = 0; bounce < MAX_BOUNCES + RR_TAIL_LEN; bounce++){
        stepForward(path);
        if(!path.keepGoing) break;

        // Collect surface emission before scattering updates throughput.
        emitFromSurface(path);
        float survivalScale = bounce < MAX_BOUNCES ? 1. : RR_TAIL;
        scatter(path, survivalScale);
        if(!path.keepGoing) break;
    }
    return path.radiance;
}

Path cameraPath(vec2 fragCoord){
    initRandom(fragCoord, sampleNumber);
    Ray ray = cameraRay(fragCoord);
    Path path = initializePath(ray);

    // Handle a camera placed inside glass or a scattering solid.
    path.region = regionAt(ray.pos);
    path.medium = mediumOf(path.region);
    return path;
}

// Fold the nth sample into the running average; discard any NaN/Inf as black.
vec3 accumulate(highp sampler2D previous, vec3 next, float n){
    if(any(isnan(next)) || any(isinf(next))) next = vec3(0.);
    if(n == 1.) return next;

    ivec2 pixel = ivec2(gl_FragCoord.xy);
    vec3 average = texelFetch(previous, pixel, 0).rgb;
    return mix(average, next, 1. / n);
}

out vec4 fragColor;

void main(){
    Path path = cameraPath(gl_FragCoord.xy);
    vec3 color = pathTrace(path);
    fragColor = vec4(accumulate(previousImage, color, sampleNumber), 1.);
}
