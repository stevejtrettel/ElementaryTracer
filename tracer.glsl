#version 300 es
precision highp float;
precision highp int;

// The path loop and pixel average are at the end of this file.
uniform highp sampler2D previousImage;
uniform float sampleNumber;
uniform vec2 iResolution;
uniform mat3 facing;
uniform vec3 location;
uniform float aperture, focalLength, fov;

const float PI = 3.14159265;
const float EPSILON = 0.001;
const float NORMAL_EPS = 0.0002;
const float maxDist = 100.;
const int maxMarchSteps = 2000;
const int maxBounces = 50;

// Use a small floor for surface offsets when a scene asks for very fine detail.
const float GEO_EPS = max(EPSILON, 0.00002);

// The marcher takes a relaxed step and checks for overshoot on the next one.
// The hit tolerance grows with distance along the ray.
const float MARCH_RELAX = 1.2;
const float MARCH_CONE  = 0.005;

// Surface lookup allows for the widest march tolerance, the incoming
// offset and a 20% margin for numerical error.
const float HIT_TOLERANCE = 1.2*GEO_EPS*(2. + MARCH_CONE*maxDist);

// Near a bounding volume, switch to the object's own distance field.
const float BOUND_MARGIN = 0.05;

// Sampling ------------------------------------------------------------

float sq(float x){ return x*x; }

float LInf_Norm(vec3 p){
    p = abs(p);
    return max(p.x, max(p.y, p.z));
}

// Each pixel gets its own PCG stream for each sample.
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

// The top 24 bits fit exactly in a float. Divide by 2^24 to get [0, 1).
float randomFloat(){
    seed = pcgStep(seed);
    return float(pcgOutput(seed) >> 8u) * (1. / 16777216.);
}

vec2 randomVec2(){
    float u = randomFloat();
    float v = randomFloat();
    return vec2(u, v);
}

// Uniform height and azimuth give uniform area on the unit sphere.
vec3 unitVec3From(vec2 u){
    float z = u.x*2. - 1.;
    float angle = u.y * 2.*PI;
    float radius = sqrt(1. - z*z);
    return vec3(radius*cos(angle), radius*sin(angle), z);
}

vec3 randomUnitVec3(){
    return unitVec3From(randomVec2());
}

// Invert the exponential CDF, keeping the argument of log positive.
float randomExponential(float mean){
    float u = randomFloat();
    return -mean * log(max(1. - u, 1e-30));
}

// Rays and camera       -----------------------------------------------

// THE RAY STRUCT
// a point and a unit direction, moved forward by flow()

struct Ray{
    vec3 pos;   // point in space
    vec3 dir;   // unit direction
};

// advance along the ray by distance t
void flow(inout Ray ray, float t){
    ray.pos += t*ray.dir;
}

// The camera looks down -z. FOV is measured across the image width.
Ray cameraRay(vec2 pixel){
    // Jitter within the pixel and account for the aspect ratio.
    pixel += randomVec2() - 0.5;
    vec2 film = (pixel / iResolution)*2. - 1.;
    film.y /= iResolution.x / iResolution.y;

    // Aim through the film point to the plane z = -focalLength.
    vec3 direction = normalize(vec3(film, -1./tan(radians(fov*0.5))));
    vec3 target = direction * (max(focalLength, 1e-4) / -direction.z);

    // Sample the lens disk uniformly. Zero aperture gives a pinhole.
    vec2 u = randomVec2();
    float theta = 2.*PI*u.x;
    float radius = aperture*sqrt(u.y);
    vec3 origin = vec3(radius*vec2(cos(theta), sin(theta)), 0.);

    // Transform from camera coordinates to world coordinates.
    return Ray(facing*origin + location, facing*normalize(target - origin));
}

// Materials and paths -------------------------------------------------

struct Material {
    // Surface
    vec3 diffuse;         // tint of diffuse and transmitted rays
    vec3 specular;        // tint of reflections
    vec3 emit;            // surface emission
    float roughness;      // blur of reflected and refracted directions
    float gloss;          // minimum reflectance (0 = Fresnel alone)
    float transmit;       // fraction of unreflected light that passes through

    // Interior
    float ior;            // index of refraction
    vec3 absorb;          // absorption per unit length
    vec3 volumeEmit;      // emission per unit length
    float meanFreePath;   // average flight length (0 disables scattering)
    float scatter;        // how much each scatter turns the ray
};

const Material white = Material(
    vec3(1), vec3(1), vec3(0), 0., 0., 0.,
    1., vec3(0), vec3(0), 0., 1.
);

// A hit describes the boundary between two media. Front always means
// the side we came from, even when we're leaving a solid.

const int ID_NONE = -1;

struct Hit{
    int objectID;   // ID_NONE if no surface claimed the landing
    Material material;
    vec3 normal;    // points back toward the incoming ray

    int frontID;    // reflection stays on this side
    int backID;     // transmission crosses to this side

    bool isSky;
};

// After stepForward, check keepGoing first, then hit.isSky.
// Only a landing claimed by an object has a surface, normal and two sides.
struct Path{
    Ray ray;
    vec3 radiance;   // light collected so far
    vec3 throughput; // weight applied to light we find farther along the path

    Material medium;
    int region;     // object containing the ray, or ID_NONE for open air

    float distance;
    Hit hit;
    bool keepGoing;     // a path can end mid-flight, before it reaches a surface
};

// Start in clear air. The camera may be inside a different medium.
Path initializePath(Ray ray){
    Path path;
    path.ray = ray;
    path.radiance = vec3(0.);
    path.throughput = vec3(1.);
    path.medium = white;
    path.region = ID_NONE;
    path.distance = 0.;
    path.hit = Hit(ID_NONE, white, vec3(0.), ID_NONE, ID_NONE, false);
    path.keepGoing = true;
    return path;
}

// Exact intersections -------------------------------------------------

// Exact ray intersection, in world coordinates: the distance along ray to the
// plane, or maxDist if the ray is parallel to it or heading away.
float halfSpaceTrace(Ray ray, vec3 centre, vec3 normal){
    float dn = dot(ray.dir, normal);
    if(abs(dn) < 1.0e-9){ return maxDist; }     //parallel
    float t = -dot(ray.pos - centre, normal)/dn;
    if(t < 0.){ return maxDist; }
    return min(t, maxDist);
}

vec3 halfSpaceNormal(vec3 p, vec3 normal){
    return normalize(normal);
}

// Exact ray intersection, in world coordinates: the distance along ray to the
// sphere, or maxDist if it is not in front of the ray. ray.dir has unit length.
// A ray that starts inside gets the far root, which a ray passing through
// glass needs.
float ballTrace(Ray ray, vec3 centre, float radius){
    vec3  oc = ray.pos - centre;
    float b  = dot(oc, ray.dir);
    float c  = dot(oc, oc) - radius*radius;
    float disc = b*b - c;
    if(disc < 0.){ return maxDist; }

    float s = sqrt(disc);
    float t = -b - s;
    if(t < 0.){ t = -b + s; }
    if(t < 0.){ return maxDist; }
    return min(t, maxDist);
}

vec3 ballNormal(vec3 p){
    return normalize(p);
}

// A parallelogram centred at centre with half-edges u and v.
// The cross products recover its two coordinates even for skew edges.
bool quadContains(vec3 q, vec3 u, vec3 v, vec3 area){
    float a = dot(cross(q, v), area);
    float b = dot(cross(u, q), area);
    return max(abs(a), abs(b)) <= dot(area, area);
}

float quadTrace(Ray ray, vec3 centre, vec3 u, vec3 v){
    vec3 area = cross(u, v);
    float facing = dot(ray.dir, area);
    if(facing == 0.) return maxDist;
    vec3 origin = ray.pos - centre;
    float t = -dot(origin, area)/facing;
    if(t < 0. || t >= maxDist) return maxDist;
    return quadContains(origin + t*ray.dir, u, v, area) ? t : maxDist;
}

vec3 quadNormal(vec3 p, vec3 u, vec3 v){
    return normalize(cross(u, v));
}

// Geometry -----------------------------------------------------------
// Signed distances in local coordinates. Pass p - center to move a shape.

float sphere(vec3 p, float radius){
    return length(p) - radius;
}

// Ring in the xy plane, axis along z.
float torus(vec3 p, float majorRadius, float minorRadius){
    vec2 profile = vec2(length(p.xy) - majorRadius, p.z);
    return length(profile) - minorRadius;
}

float box(vec3 p, vec3 halfSize){
    vec3 q = abs(p) - halfSize;
    return length(max(q, 0.)) + min(max(q.x, max(q.y, q.z)), 0.);
}

// Capped cylinder along y.
float cylinder(vec3 p, float radius, float halfHeight){
    vec2 q = vec2(length(p.xz) - radius, abs(p.y) - halfHeight);
    return length(max(q, 0.)) + min(max(q.x, q.y), 0.);
}

// Distance to the closest point on the segment, minus its radius.
float capsule(vec3 p, vec3 a, vec3 b, float radius){
    vec3 ab = b - a;
    float lengthSquared = dot(ab, ab);
    if(lengthSquared == 0.) return sphere(p - a, radius);
    float t = clamp(dot(p - a, ab) / lengthSquared, 0., 1.);
    return sphere(p - a - t*ab, radius);
}

// Plane through the origin. The negative side is inside.
float plane(vec3 p, vec3 unitNormal){
    return dot(p, unitNormal);
}

// The viewer inserts the handwritten scene here.
#pragma scene

// Scenes only need to define the extra hooks they use.
#ifndef SCENE_SHEETS
bool isSheet(int id){ return false; }
#endif

float gSDF[N_OBJ];
void sdfAll(vec3 p){
    for(int i = 0; i < N_OBJ; i++) gSDF[i] = sdfOf(i, p);
}

#ifndef SCENE_CUSTOM_MARCH
float sdf_Scene(vec3 p){
    float gap = maxDist;
    for(int i = 0; i < N_OBJ; i++) gap = min(gap, abs(sdfOf(i, p)));
    return gap;
}
#endif

// The region ID selects the interior the ray travels through.
#ifndef SCENE_AMBIENT_MEDIUM
const Material ambient = white;
#endif

Material mediumOf(int id){
    if(id == ID_NONE) return ambient;
    return materialOf(id);
}

// Scattering ----------------------------------------------------------

// REFLECTION AND REFRACTION

// Schlick's approximation uses the angle on the lower-index side.
// Gloss raises the minimum reflectivity and keeps the bright grazing rim.
float reflectChance(float ratio, float cosine, float gloss){
    if(ratio == 1. && gloss == 0.) return 0.;

    float r0 = sq((ratio - 1.) / (ratio + 1.));
    float fresnel = r0 + (1. - r0)*pow(1. - cosine, 5.);
    return gloss + (1. - gloss)*fresnel;
}

// Blend directions with a linear weight, then return to the unit sphere.
vec3 blurDirection(vec3 dir, vec3 randomDir, float amount){
    vec3 blended = mix(dir, randomDir, amount);
    if(blended == vec3(0.)) return dir;  // opposite directions at half strength
    return normalize(blended);
}

// Integrate emit * exp(-absorb * t) along the ray.
vec3 volumeEmission(vec3 emit, vec3 absorb, float dist){
    vec3 x = absorb * dist;  // optical depth
    const vec3 threshold = vec3(0.001);

    // Near zero, subtracting exp(-x) from 1 loses precision.
    // Use the Taylor expansion for just those channels.
    vec3 taylor = 1. - x/2.;
    vec3 exact = (1. - exp(-x)) / max(x, threshold);

    return emit * dist * mix(taylor, exact, greaterThanEqual(x, threshold));
}

void applyMedium(inout Path path, float dist){
    vec3 emit = path.medium.volumeEmit;
    vec3 absorb = path.medium.absorb;

    // Collect the light emitted along this segment.
    if(emit != vec3(0.)){
        path.radiance += path.throughput * volumeEmission(emit, absorb, dist);
    }

    // Light from farther away travels through the whole segment.
    path.throughput *= exp(-absorb * dist);
}

// If no object claimed the landing, hit.material still holds the old finish.
void emitFromSurface(inout Path path){
    if(path.hit.objectID != ID_NONE){
        path.radiance += path.throughput * path.hit.material.emit;
    }
}

// ROULETTE
// Dim paths are less likely to continue. A path that survives with
// probability p carries 1/p times the light, so the average stays the same.

void roulette(inout Path path, float scale, float draw){
    // past maxBounces, scale lowers the chance of survival even for bright paths
    float p = scale * min(LInf_Norm(path.throughput), 1.);

    // draw is in [0, 1). At p = 0 even a draw of zero ends the path.
    if(draw >= p){
        path.keepGoing = false;
        return;
    }
    path.throughput /= p;
}

void roulette(inout Path path, float scale){ roulette(path, scale, randomFloat()); }
void roulette(inout Path path){ roulette(path, 1.); }

// At each surface choose reflection, transmission or diffuse scattering.
// Each event's probability already accounts for its share of the light.
void scatter(inout Path path, float survivalScale){

    // No surface claimed this point. Move forward to clear the missed hit.
    if(path.hit.objectID == ID_NONE){
        roulette(path, survivalScale);
        if(path.keepGoing) flow(path.ray, 10.*GEO_EPS);
        return;
    }

    Material surface = path.hit.material;
    vec3 n = path.hit.normal;

    // Snell's law. Compute the transmitted angle once for both Fresnel
    // and the direction of the refracted ray.
    float ratio = mediumOf(path.hit.frontID).ior / mediumOf(path.hit.backID).ior;
    float cosI = clamp(-dot(path.ray.dir, n), 0., 1.);
    float sinT2 = ratio*ratio*(1. - cosI*cosI);
    float cosT = sqrt(max(0., 1. - sinT2));

    // Evaluate Fresnel on the side with the lower index.
    float cosine = ratio > 1. ? cosT : cosI;
    float probSpecular = reflectChance(ratio, cosine, surface.gloss);
    float probTransmit = (1. - probSpecular)*surface.transmit;

    // Beyond the critical angle cosT is zero, so Fresnel gives 1.
    // Inside frosted glass the clear fraction reflects and the rest scatters.
    bool leaving = path.hit.frontID == path.hit.objectID;
    if(sinT2 > 1. && leaving && surface.transmit > 0.){
        probSpecular = surface.transmit;
        probTransmit = 0.;
    }

    // Choose the event and apply its tint before roulette.
    float draw = randomFloat();
    bool specular = draw < probSpecular;
    bool transmit = !specular && draw < probSpecular + probTransmit;
    vec3 diffuseDir = normalize(n + randomUnitVec3());

    if(specular){
        // Reflections whiten toward grazing angles.
        path.throughput *= mix(surface.specular, vec3(1.), pow(1. - cosI, 5.));
    }
    else{
        path.throughput *= surface.diffuse;
    }

    roulette(path, survivalScale);
    if(!path.keepGoing) return;

    // Push along the normal to clear the surface even at grazing angles.
    vec3 outward = transmit ? -n : n;
    vec3 origin = path.ray.pos + 7.*GEO_EPS*outward;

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
        dir = diffuseDir; // cosine-weighted hemisphere
    }

    // Only transmission changes sides.
    path.region = transmit ? path.hit.backID : path.hit.frontID;
    path.medium = mediumOf(path.region);
    path.ray = Ray(origin, dir);
}

// Surface normals and the media on each side --------------------------

// The scene supplies a signed distance field (SDF) for each object.
// sdfAll fills gSDF once per lookup, in order from inner to outer.
// The first matching object wins when several share a boundary.

// Estimate the gradient in world space with four tetrahedral samples.
vec3 normalOf(int id, vec3 p){
    vec2 k = vec2(1., -1.) * 0.5773;
    return normalize(
        k.xyy * sdfOf(id, p + k.xyy*NORMAL_EPS) +
        k.yyx * sdfOf(id, p + k.yyx*NORMAL_EPS) +
        k.yxy * sdfOf(id, p + k.yxy*NORMAL_EPS) +
        k.xxx * sdfOf(id, p + k.xxx*NORMAL_EPS)
    );
}

int regionAt(vec3 p){
    sdfAll(p);
    for(int i = 0; i < N_OBJ; i++){
        if(gSDF[i] < 0.) return i;
    }
    return ID_NONE;
}

// Both lookups below use the distances sampled by readSurface.
int surfaceID(){
    for(int i = 0; i < N_OBJ; i++){
        if(abs(gSDF[i]) < HIT_TOLERANCE) return i;
    }
    return ID_NONE;
}

int otherRegion(int id){
    // A shared wall takes priority over any enclosing solid.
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
    vec3 n = normalOf(id, p);
    bool leaving = dot(path.ray.dir, n) > 0.;

    path.hit.material = materialOf(id);
    path.hit.normal = leaving ? -n : n;

    // Sheets have no interior. The surrounding medium touches both faces.
    int inside = isSheet(id) ? other : id;
    path.hit.frontID = leaving ? inside : other;
    path.hit.backID = leaving ? other : inside;
}

// Read the material from the incoming side, then leave from the surface.
void landOnSurface(inout Path path, float dist, float backoff){
    vec3 nearSide = path.ray.pos + max(0., dist - backoff)*path.ray.dir;
    readSurface(path, nearSide);
    flow(path.ray, dist);
}

// Blue room and two spherical emitters --------------------------------
// The floor is y = 0. A camera outside sees through the nearest wall.
const vec3 roomCenter = vec3(0., 6., 3.);
const vec3 roomHalf = vec3(10., 6., 11.);
const Material blueRoom = Material(
    0.15 * vec3(171, 203, 240) / 255., vec3(1), vec3(0), 0., 0., 0.,
    1., vec3(0), vec3(0), 0., 1.
);

struct Lamp {
    vec3 center;
    float radius;
    vec3 emission;
};

const Lamp lamps[] = Lamp[](
    Lamp(vec3(-4., 6.,  3.), 2.0, 9. * vec3(1., 0.89, 0.76)),
    Lamp(vec3( 5., 8., -3.), 1.7, 9. * vec3(0.6, 0.8, 1.))
);

float roomTrace(Ray ray, vec3 centre, vec3 halfSize){
    vec3  o  = ray.pos - centre;
    vec3  t0 = (-halfSize - o)/ray.dir;
    vec3  t1 = ( halfSize - o)/ray.dir;
    vec3  tm = max(t0, t1);
    vec3  tn = min(t0, t1);
    float t  = min(tm.x, min(tm.y, tm.z));
    if(t < 0. || max(tn.x, max(tn.y, tn.z)) > t){ return maxDist; }
    return min(t, maxDist);
}

vec3 boxNormal(vec3 p, vec3 halfSize){
    vec3 d = abs(p) - halfSize;
    if(d.y >= d.x && d.y >= d.z) return vec3(0., sign(p.y), 0.);
    if(d.x >= d.z) return vec3(sign(p.x), 0., 0.);
    return vec3(0., 0., sign(p.z));
}

// The room follows the subject IDs. Lamps follow the room.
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
        n = -boxNormal(p - roomCenter, roomHalf);
        material = blueRoom;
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
    path.hit = Hit(id, material, n, path.region, path.region, false);
}

// March only as far as the closest exact hit --------------------------

// March the scene's distance field up to the nearest exact hit or the sky.
float raymarch(Ray ray, float stopDist){
    float t = 0.;
    float previousRadius = 0.;
    float stepLength = 0.;
    for(int i = 0; i < maxMarchSteps; i++){
        float radius = sdf_Scene(ray.pos);

        // If consecutive spheres don't overlap, the last step may have
        // skipped a surface. Back up to the edge of the previous sphere.
        // Tangent spheres can touch right on a sheet. Allow for roundoff.
        bool overshot = stepLength > previousRadius &&
                        previousRadius + radius <= stepLength * 1.000001;
        if(overshot){
            stepLength = previousRadius - stepLength;
        }
        else{
            float tolerance = EPSILON * (1. + MARCH_CONE * t);
            if(radius < tolerance){
                return clamp(t + radius, 0., stopDist);
            }

            // Only the safe radius can rule out a closer surface.
            if(t + radius > stopDist){
                return stopDist;
            }
            stepLength = radius * MARCH_RELAX;
        }
        previousRadius = radius;

        // Fall back to a safe step if the longer one would cross the stop.
        if(t + stepLength > stopDist) stepLength = radius;

        t += stepLength;
        if(t > stopDist){
            return stopDist;
        }
        flow(ray, stepLength);
    }

    return stopDist;
}

// Find the nearest exact hit before marching the subject SDF.
float traceStop(Ray ray, out int environment){
    float stop = traceRoom(ray, environment);
#ifdef SCENE_EXACT
    float exact = trace_Scene(ray);
    if(exact <= stop){
        stop = exact;
        environment = ID_NONE;
    }
#endif
    return stop;
}

float raytrace(Ray ray, out int environment){
    float stop = traceStop(ray, environment);
    float dist = raymarch(ray, stop);
    if(dist < stop) environment = ID_NONE;
    return dist;
}

// Scattering inside solids --------------------------------------------

// A random walk through wax, jade, milk, ... until the next surface.
// The object's signed distance is negative inside it.
// Assume the ray starts inside and the proposed flight ends outside.
// Bisect the flight, keeping the last point on the inside.
float distanceToBoundary(Ray ray, float dist, int region){
    float a = 0.;
    float b = dist;

    for(int i = 0; i < 16; i++){
        float mid = (a + b)/2.;
        vec3 p = ray.pos + mid*ray.dir;
        if(sdfOf(region, p) < 0.) a = mid;
        else b = mid;
    }
    return a;
}

// We trust the normal push to start the walk inside the solid. It can
// jump through a thin wall or fall short if the surface estimate is off.
void mediumWalk(inout Path path){
    Material medium = path.medium;
    path.distance = 0.;
    path.hit.isSky = false;

    for(int i = 0; i < 1000; i++){
        float dist = randomExponential(medium.meanFreePath);
        vec3 next = path.ray.pos + dist*path.ray.dir;

        // Travel to the next particle, or to the surface if it comes first.
        bool hitSurface = sdfOf(path.region, next) >= 0.;
        if(hitSurface) dist = distanceToBoundary(path.ray, dist, path.region);

        applyMedium(path, dist);
        path.distance += dist;

        if(hitSurface){
            landOnSurface(path, dist, GEO_EPS/2.);
            return;
        }

        path.ray.pos = next;
        roulette(path);
        if(!path.keepGoing) return;

        path.ray.dir = blurDirection(path.ray.dir, randomUnitVec3(), medium.scatter);
    }

    // Safety limit for a ray trapped in the interior.
    path.keepGoing = false;
}

// Trace one path ------------------------------------------------------

void stepForward(inout Path path){
    if(path.region != ID_NONE && path.medium.meanFreePath > 0.){
        mediumWalk(path);
        return;
    }

    // Travel straight through air and non-scattering solids.
    int environment;
    float dist = raytrace(path.ray, environment);
    path.distance = dist;
    path.hit.isSky = dist >= maxDist;
    applyMedium(path, dist);
    if(path.hit.isSky) flow(path.ray, dist);
    else if(environment != ID_NONE) landOnEnvironment(path, dist, environment);
    else landOnSurface(path, dist, GEO_EPS);
}

// Give long paths a few extra chances to find light, especially in glass.
// Roulette compensates surviving paths for the lower survival probability.
const int   RR_TAIL_LEN = 12;
const float RR_TAIL     = 0.75;

vec3 pathTrace(Path path, out float firstHit){
    firstHit = 0.;

    for(int bounce = 0; bounce < maxBounces + RR_TAIL_LEN; ++bounce){
        stepForward(path);
        if(!path.keepGoing) break;

        if(path.hit.isSky) break; // no light outside the room
        if(bounce == 0) firstHit = path.distance;

        // Collect the surface's own light before the bounce changes the weight.
        emitFromSurface(path);
        float survivalScale = bounce < maxBounces ? 1. : RR_TAIL;
        scatter(path, survivalScale);
        if(!path.keepGoing) break;
    }

    return path.radiance;
}

// One pixel -----------------------------------------------------------

Path cameraPath(vec2 fragCoord){
    initRandom(fragCoord, sampleNumber);
    Ray ray = cameraRay(fragCoord);
    Path path = initializePath(ray);

    // The camera can start inside glass or a scattering solid.
    path.region = regionAt(ray.pos);
    path.medium = mediumOf(path.region);
    return path;
}

// Average one more sample into the image. A bad sample counts as black.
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
    float firstHit;
    vec3 color = pathTrace(path, firstHit);
    fragColor = vec4(accumulate(previousImage, color, sampleNumber), firstHit);
}
