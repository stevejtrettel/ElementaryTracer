# Elementary Tracer

A small, readable path tracer for mathematicians.

[Explore the scenes](https://stevejtrettel.github.io/ElementaryTracer/) or [learn to draw a surface](https://stevejtrettel.github.io/ElementaryTracer/#write).

Elementary Tracer grew out of [PathTracer](https://github.com/stevejtrettel/PathTracer),
a project I started in 2020. Each scene is a single hand-written GLSL file.

## Try a scene in your browser

Open the [saddle](https://stevejtrettel.github.io/ElementaryTracer/viewer.html?scene=formula),
click the sample count, and choose **GLSL**. Edit the first function and
press **Run**, Ctrl+Enter or ⌘Enter. A successful edit restarts sampling
from the same camera. If compilation fails, the previous render continues.
Choose **Download GLSL** to keep your edits before leaving or reloading.

Prefer your own text editor? On the [homepage](https://stevejtrettel.github.io/ElementaryTracer/), choose
**Download template**. Edit the first function in `formula.glsl`, save it,
then choose **Run GLSL** or drop the file on the homepage. Your browser
keeps the selected copy in this tab. Select it again after each edit.

## Run locally

[Download the code](https://github.com/stevejtrettel/ElementaryTracer/archive/refs/heads/main.zip)
and unzip it. In the folder containing `index.html`, start Python 3’s web server.

```sh
python3 -m http.server 8000 --bind 127.0.0.1
```

Open [127.0.0.1:8000](http://127.0.0.1:8000/). Press Ctrl+C in the
terminal to stop the server. No npm install or build step is needed.
Both methods require WebGL2 and `EXT_color_buffer_float`.

Open a scene from the homepage. Drag to orbit, right-drag to pan and scroll to dolly. Click the sample count
in the lower right to open the camera sliders. Choose **GLSL** to edit the current scene or **Save PNG** to save the image.

Each frame adds one sample per pixel (spp). Moving the camera or changing
the lens starts the average over. Exposure changes only the display.
**Save PNG** saves the current canvas without the controls.

## Draw your own equation

Open the [saddle](http://localhost:8000/?scene=formula). Edit the first
function in [scenes/formula.glsl](scenes/formula.glsl), save,
and reload the page. The tracer draws the points where **F(x,y,z) = 0**.

```glsl
float F(float x, float y, float z){
    return y - x*x + z*z;
}
```

Here y points up. To graph y = g(x,z), return y − g(x,z). Try replacing
just the return line with any of these.

| Surface | Return line |
| --- | --- |
| A sphere | `return x*x + y*y + z*z - 1.0;` |
| A wavy sheet | `return y - 0.3*sin(5.0*x)*cos(5.0*z);` |
| A hyperboloid | `return x*x + z*z - y*y - 0.25;` |

Use explicit multiplication and decimal constants. In GLSL, `^` does
not mean exponentiation. The example shows the part inside a ball of
radius 1.35 about the local origin. Change `radius` to see more.

The rest of that file estimates the gradient by sampling F on either
side of the point. It uses the distance to the zero set of the linear
approximation to decide how far to advance. Smooth equations with
nonzero gradient on the surface work best. Small features and singular
points can be missed. For finer detail try lowering the step cap `0.08`.

## Examples

Open these URLs while running the server on port 8000.

- [Three balls](http://localhost:8000/viewer.html) pairs the same sphere formula with
  paint, gold and glass. [Source](scene.glsl)
- [Interlocking rings](http://localhost:8000/?scene=links) rotates two tori
  in opposite directions. Orbit to follow the brass through the sea glass.
  [Source](scenes/links.glsl)
- [Porcelain gyroid](http://localhost:8000/?scene=gyroid) clips a periodic
  surface to a sphere. Try changing the thickness from 0.018 to 0.032.
  [Source](scenes/gyroid.glsl)
- [Barth sextic](http://localhost:8000/?scene=marble) clips a gilded sheet
  just inside a glass marble. Try changing `scale` from 0.68 to 1.1 to zoom in.
  The gradient gives a local distance estimate that can lose detail near nodes.
  [Source](scenes/marble.glsl)
- [Negroni](http://localhost:8000/?scene=negroni) reuses one cavity for
  the inside of the tumbler and the outside of the drink. Change `level`
  to see how absorption varies with the distance through the liquid.
  [Source](scenes/negroni.glsl)

The Negroni combines the [December 31, 2020 tumbler](https://github.com/stevejtrettel/PathTracer/blob/da7183407de6f124f80842a85aa912536602a83f/glsl/accShader/09basicObjects.glsl)
with the [December 30 drink recipe](https://github.com/stevejtrettel/PathTracer/blob/2011d7e7b7e51b0b2339bbb8df00a7c8e6f1a1cc/glsl/accShader/10scene.glsl).
Both materials use full transmission after Fresnel reflection. The tracer
handles the shared glass–liquid interface.

To add an example, create `scenes/myShape.glsl` and open
`/?scene=myShape`. Use letters, digits, underscores or hyphens for the
file name before `.glsl`. Without a scene name the viewer loads the root `scene.glsl`.

### Hand-written studies

Each source file contains the geometry and materials for one scene.

| Scene | Construction | Code |
| --- | --- | --- |
| [Hopf fibration](http://localhost:8000/?scene=hopf) | Lift points to S³, apply the Hopf map, then measure chord distance to ten points on S². | [GLSL](scenes/hopf.glsl) |
| [Dandelin spheres](http://localhost:8000/?scene=dandelin) | Inscribe two spheres in a cone. They touch the cutting plane at the foci of the ellipse. | [GLSL](scenes/dandelin.glsl) |
| [Jade cinquefoil](http://localhost:8000/?scene=jade) | Thicken a (2,5) torus knot and let light scatter through the stone. | [GLSL](scenes/jade.glsl) |
| [Nested glass](http://localhost:8000/?scene=nested) | Surround an amber sphere with two hollow, rounded glass cubes turned in opposite directions. | [GLSL](scenes/nested.glsl) |
| [Two balls, three ways](http://localhost:8000/?scene=csg) | Compare the union, intersection and difference of two balls from left to right. | [GLSL](scenes/csg.glsl) |
| [Drilled cube](http://localhost:8000/?scene=drilled) | Intersect a cube with a ball, then subtract the union of three cylinders. | [GLSL](scenes/drilled.glsl) |
| [Steinmetz solid](http://localhost:8000/?scene=steinmetz) | Intersect perpendicular cylinders in emerald glass. | [GLSL](scenes/steinmetz.glsl) |
| [Ruled hyperboloid](http://localhost:8000/?scene=hyperboloid) | Twist two families of straight rods by opposite angles. | [GLSL](scenes/hyperboloid.glsl) |
| [Copper trefoil](http://localhost:8000/?scene=trefoil) | Follow a closed parametric curve with 96 short capsules. | [GLSL](scenes/trefoil.glsl) |
| [Möbius band](http://localhost:8000/?scene=mobius) | Turn a rounded rectangle through half a revolution as it travels around a circle. | [GLSL](scenes/mobius.glsl) |
| [Clebsch cubic](http://localhost:8000/?scene=clebsch) | Write the cubic in symmetric polynomials and estimate distance using its gradient. | [GLSL](scenes/clebsch.glsl) |
| [Menger sponge](http://localhost:8000/?scene=menger) | Repeat three perpendicular square tunnels at three scales. | [GLSL](scenes/menger.glsl) |
| [Apollonian packing](http://localhost:8000/?scene=apollonian) | Start with four tangent balls and fill the gaps twice, giving 29 spheres. | [GLSL](scenes/apollonian.glsl) |
| [Beer and foam](http://localhost:8000/?scene=beer) | Share a boundary between absorbing amber liquid and a scattering foam head. | [GLSL](scenes/beer.glsl) |
| [Double-walled espresso cup](http://localhost:8000/?scene=espresso) | Cut a sealed air gap between the coffee bowl and the outer glass. | [GLSL](scenes/espresso.glsl) |
| [Chess pawns](http://localhost:8000/?scene=pawn) | Turn a profile of circular arcs and straight segments, then finish two copies in different lacquers. | [GLSL](scenes/pawn.glsl) |

Try changing the twist in the hyperboloid or the frequencies in the knot.
The trefoil and the hyperboloid test every segment near the object, so
increasing the count costs more per sample. The cubic uses a local estimate
and can miss fine detail near grazing rays.

## More things to draw

- **A spherical shell.** Cut a smaller sphere out of a larger one. Offset
  the cavity to make one side absorb more light than the other.
- **A bottle of Campari.** Revolve a profile to make the body and neck.
  Use the Negroni's shared cavity to fill the bottle.

## Write a scene

Open the [default viewer](http://127.0.0.1:8000/viewer.html), edit [scene.glsl](scene.glsl) and reload. Start with the three balls, or
replace the whole file with this blue ring.

```glsl
float ring(vec3 p){
    return torus(p - vec3(0., 1.3, 0.), 1., 0.3);
}

Material blue(){
    Material m = white;
    m.diffuse = vec3(0.1, 0.3, 0.8);
    return m;
}

const int N_OBJ = 1;

float sdfOf(int id, vec3 p){ return ring(p); }
Material materialOf(int id){ return blue(); }
```

### Geometry

Read `sdfOf(id, p)` as a function of a point p in space. For a solid
the value is negative inside, zero on the boundary and positive outside.
Its magnitude tells the tracer how far to step along a ray. A lower
bound on distance is enough. Some examples use a local approximation.

| GLSL | Meaning |
| --- | --- |
| `vec3 p` | A point or vector (x, y, z) |
| `p.xz`, `p.yzx` | Select (x, z) or reorder to (y, z, x) |
| `p*p`, `dot(p,p)` | (x², y², z²) and x² + y² + z² respectively |
| `length(p)` | Euclidean norm |
| `f(p - center)` | Translate the shape to center |
| `s * f(p / s)` | Enlarge by a positive factor s |
| `min(a,b)`, `max(a,b)` | Union and intersection of two solids |
| `max(a,-b)` | Remove B from A |
| `abs(a) - r` | A shell extending r to either side of a signed distance surface |

To turn a shape, rotate the query point through the opposite angle.
GLSL lists matrix entries one column at a time. For example,
`mat2(c, -s, s, c)` sends (x,y) to (cx + sy, −sx + cy).

The tracer supplies these basic shapes.

| Function | Geometry |
| --- | --- |
| `sphere(p, radius)` | Ball centered at the origin |
| `torus(p, majorRadius, minorRadius)` | Ring in the xy plane |
| `box(p, halfSize)` | Axis-aligned box with three half-widths |
| `cylinder(p, radius, halfHeight)` | Capped cylinder along y |
| `capsule(p, a, b, radius)` | Segment from a to b with rounded ends |
| `plane(p, unitNormal)` | Half-space bounded by a plane through the origin |

You can also define your own structs in `scene.glsl`. Replace the `ring`
function above with this gyroid clipped to a sphere, then change
`return ring(p);` to `return sdf(p, piece);`.

```glsl
struct Gyroid {
    vec3 center;
    float radius;
    float frequency;
    float thickness;
};

float sdf(vec3 p, Gyroid g){
    p -= g.center;
    vec3 q = g.frequency * p;
    float x = q.x, y = q.y, z = q.z;
    float f = sin(x)*cos(y) + sin(y)*cos(z) + sin(z)*cos(x);
    // Each partial derivative is bounded by twice the frequency.
    float d = abs(f) / (2. * sqrt(3.) * g.frequency) - g.thickness;
    return max(d, sphere(p, g.radius));
}

const Gyroid piece = Gyroid(vec3(0., 1.5, 0.), 1.5, 3., 0.04);
```

### Materials and object IDs

Use the same object IDs in both functions, from 0 to `N_OBJ - 1`.
`sdfOf` returns a signed distance (negative inside). `materialOf` returns
the fixed material for that ID. List nested objects from inner to outer.
Start from `white`,
a matte white surface with a clear interior, and set just the fields you
need. Colors are linear RGB. For tinted glass, leave the surface white
and set absorption so thicker parts look darker.

For subsurface scattering, set `m.meanFreePath` to a positive distance
in a transmitting solid. For example, try `m.meanFreePath = 0.3;` and
`m.scatter = 0.6;` in `glass()`. The random walk stays inside the solid
using `sdfOf`. The default of zero keeps rays straight between surfaces.

The viewer replaces `#pragma scene` in the tracer with the contents of the
selected scene file. Shader errors with source number 1 refer to that file.

### Room color

The room defaults to muted blue. To change the walls, floor and ceiling,
add one line at the top of the scene, as in the [drilled cube](scenes/drilled.glsl).
Use linear RGB reflectances between 0 and 1. Omit the line to restore blue.

```glsl
#define ROOM_COLOR vec3(0.18, 0.105, 0.075)
```

The floor is at y = 0. Two emissive spheres provide a warm key and a cool
rim. Camera paths find them by chance, so let the image accumulate.
There is no sky light outside the room.

## Read the code

- [tracer.glsl](tracer.glsl) defines the camera, materials and intersections.
  Start at the bottom with main and pathTrace. Each bounce calls stepForward,
  collects emission, then scatters. The last line averages the sample into
  the previous image. Alpha carries the first hit distance.
- [main.js](main.js) inserts the scene at the marked line, alternates two
  floating-point textures and tone maps the result for display.
- [camera.js](camera.js) controls mouse navigation and the starting pose.
  [viewer.html](viewer.html) holds the canvas and camera panel.
