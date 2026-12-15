// Orbit a point on the optical axis. Panning moves that point with the camera.
export function camera(canvas, onChange) {
    // Original threeBalls camera, looking down from (0, 4, 10).
    let yaw = 0, pitch = Math.atan2(0.2873, 0.9578)
    let distance = 10 / Math.cos(pitch)
    const target = [0, 4 - distance * Math.sin(pitch), 0]
    let right, up

    function update() {
        const s = Math.sin(yaw), c = Math.cos(yaw)
        const u = Math.sin(pitch), v = Math.cos(pitch)
        right = [c, 0, -s]
        up = [-s*u, v, -c*u]
        const back = [s*v, u, c*v]
        const eye = target.map((x, i) => x + distance * back[i])
        onChange(eye, [...right, ...up, ...back])
    }

    canvas.oncontextmenu = e => e.preventDefault()
    canvas.onpointerdown = e => canvas.setPointerCapture(e.pointerId)
    canvas.onpointermove = e => {
        if (!canvas.hasPointerCapture(e.pointerId)) return
        const dx = e.movementX, dy = e.movementY
        if (e.buttons === 1) {
            yaw -= dx * 0.004
            pitch = Math.max(-1.57, Math.min(1.57, pitch + dy * 0.004))
        } else if (e.buttons === 2) {
            const input = document.querySelector('#fov')
            if (!input.value || !input.validity.valid) return
            const fov = input.valueAsNumber
            const scale = 2 * distance * Math.tan(fov * Math.PI / 360) / canvas.clientWidth
            for (let i = 0; i < 3; i++)
                target[i] += scale * (dy * up[i] - dx * right[i])
        } else return
        update()
    }

    canvas.onwheel = e => {
        e.preventDefault()
        const delta = Math.max(-120, Math.min(120, e.deltaY))
        distance = Math.max(0.01, distance * Math.exp(delta * 0.0015))
        update()
    }
    update()
}
