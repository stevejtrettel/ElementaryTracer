import { camera } from './camera.js'

const canvas = document.querySelector('canvas')
const gl = canvas.getContext('webgl2', { preserveDrawingBuffer: true })
const counter = document.querySelector('output')

async function source(file) {
    const response = await fetch(file)
    if (!response.ok) throw Error(file + ' ' + response.statusText)
    return response.text()
}

// One triangle covers the screen. Each fragment shades one pixel.
function program(fragment) {
    const vertex = `#version 300 es
        void main(){
            vec2 p = vec2(gl_VertexID == 1 ? 3. : -1., gl_VertexID == 2 ? 3. : -1.);
            gl_Position = vec4(p, 0., 1.);
        }`
    const id = gl.createProgram()
    for (const [type, code] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]]) {
        const shader = gl.createShader(type)
        gl.shaderSource(shader, code)
        gl.compileShader(shader)
        gl.attachShader(id, shader)
        gl.deleteShader(shader) // The program keeps it alive until we replace the scene.
        if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) {
            const message = gl.getShaderInfoLog(shader)
            gl.deleteProgram(id)
            throw Error(message)
        }
    }
    gl.linkProgram(id)
    if (!gl.getProgramParameter(id, gl.LINK_STATUS)) {
        const message = gl.getProgramInfoLog(id)
        gl.deleteProgram(id)
        throw Error(message)
    }
    return id
}

// Keep the running average in linear light. Tone map only for display.
const displayShader = `#version 300 es
    precision highp float;
    uniform highp sampler2D image;
    uniform float exposure;
    out vec4 color;
    void main(){
        vec3 x = exposure * texelFetch(image, ivec2(gl_FragCoord.xy), 0).rgb;
        // ACES filmic fit by Krzysztof Narkowicz
        vec3 mapped = (x*(2.51*x + 0.03)) / (x*(2.43*x + 0.59) + 0.14);
        color = vec4(pow(clamp(mapped, 0., 1.), vec3(1./2.2)), 1.);
    }`

function target() {
    const texture = gl.createTexture()
    gl.bindTexture(gl.TEXTURE_2D, texture)
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST)
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST)
    const buffer = gl.createFramebuffer()
    gl.bindFramebuffer(gl.FRAMEBUFFER, buffer)
    gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, texture, 0)
    return { texture, buffer }
}

function draw(shader, texture, buffer) {
    gl.useProgram(shader)
    gl.bindTexture(gl.TEXTURE_2D, texture)
    gl.bindFramebuffer(gl.FRAMEBUFFER, buffer)
    gl.drawArrays(gl.TRIANGLES, 0, 3)
}

async function start() {
    if (!gl?.getExtension('EXT_color_buffer_float'))
        throw Error('Elementary Tracer needs WebGL2 with floating-point render targets.')

    const tracer = await source('tracer.glsl')
    const params = new URLSearchParams(location.search)
    const name = params.get('scene')
    if (name && !/^[a-zA-Z0-9_-]+$/.test(name)) throw Error('Invalid scene name')
    const scene = params.has('local')
        ? sessionStorage.getItem('ElementaryTracer.scene')
        : await source(name ? `scenes/${name}.glsl` : 'scene.glsl')
    if (!scene) throw Error('Choose a scene file on the homepage to run it in this tab.')

    const dialog = document.querySelector('dialog')
    const editor = document.querySelector('textarea')
    const errors = document.querySelector('#errors')
    editor.value = scene
    editor.setSelectionRange(0, 0)
    const split = params.has('edit')
    const openEditor = () => split ? dialog.show() : dialog.showModal()
    document.querySelector('#source').onclick = openEditor
    if (split) openEditor()
    document.querySelector('#run').onclick = run
    editor.onkeydown = event => {
        if (event.key === 'Enter' && (event.metaKey || event.ctrlKey)) {
            event.preventDefault()
            run()
        }
    }

    const display = program(displayShader)
    let trace, sampleNumber, eye, facing
    let previous = target(), next = target()
    let samples = 0
    const uniform = name => gl.getUniformLocation(trace, name)

    function run() {
        // Keep the current program and its accumulated image if compilation fails.
        let replacement
        try {
            const code = '\n#line 1 1\n' + editor.value + '\n#line 1 2\n'
            replacement = program(tracer.replace('#pragma scene', () => code))
        } catch (error) {
            errors.textContent = error.message
            if (!dialog.open) openEditor()
            return
        }
        if (trace) gl.deleteProgram(trace)
        else requestAnimationFrame(frame)
        trace = replacement
        sampleNumber = uniform('sampleNumber')
        samples = 0
        errors.textContent = ''
        if (!split) dialog.close()
    }

    camera(canvas, (position, rotation) => {
        eye = position
        facing = rotation
        samples = 0
    })

    function resize() {
        canvas.width = canvas.clientWidth
        canvas.height = canvas.clientHeight
        gl.viewport(0, 0, canvas.width, canvas.height)
        for (const { texture } of [previous, next]) {
            gl.bindTexture(gl.TEXTURE_2D, texture)
            gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA32F, canvas.width, canvas.height,
                0, gl.RGBA, gl.FLOAT, null)
        }
        samples = 0
    }
    new ResizeObserver(resize).observe(canvas)

    const sliders = document.querySelectorAll('input')
    for (const input of sliders) {
        input.oninput = () => {
            input.nextElementSibling.textContent = input.value
            if (input.id === 'exposure') {
                gl.useProgram(display)
                gl.uniform1f(gl.getUniformLocation(display, 'exposure'), input.valueAsNumber)
            } else samples = 0
        }
        input.oninput()
    }

    function download(filename, url) {
        const link = document.createElement('a')
        link.download = filename
        link.href = url
        link.click()
    }
    document.querySelector('#save').onclick = () => download('scene.png', canvas.toDataURL())
    document.querySelector('#download').onclick = () => {
        const url = URL.createObjectURL(new Blob([editor.value], { type: 'text/plain' }))
        download((name || 'scene') + '.glsl', url)
        URL.revokeObjectURL(url)
    }

    function frame() {
        gl.useProgram(trace)
        // Each new render starts with the current view and lens settings.
        if (samples === 0) {
            gl.uniform2f(uniform('iResolution'), canvas.width, canvas.height)
            gl.uniform3fv(uniform('location'), eye)
            gl.uniformMatrix3fv(uniform('facing'), false, facing)
            for (const input of sliders) {
                if (input.id !== 'exposure') gl.uniform1f(uniform(input.id), input.valueAsNumber)
            }
        }
        gl.uniform1f(sampleNumber, ++samples)
        draw(trace, previous.texture, next.buffer)
        draw(display, next.texture, null)
        ;[previous, next] = [next, previous]
        counter.value = samples + ' spp'
        requestAnimationFrame(frame)
    }
    run()
}

start().catch(error => {
    const message = document.body.appendChild(document.createElement('pre'))
    message.textContent = error.message + '\n\n'
    const retry = document.createElement('a')
    retry.href = './#write'
    retry.textContent = 'Back to Run GLSL'
    retry.style.color = '#b9cde1'
    message.append(retry)
})
