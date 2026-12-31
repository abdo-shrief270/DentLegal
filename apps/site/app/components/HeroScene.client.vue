<script setup lang="ts">
// The hero's 3D scene: a glossy tooth inside a shield frame, an orbiting gold ring and drifting particles. three.js is
// bundled with the site (no CDN, so the CSP stays 'self') and loaded only in the browser after the page is shown.
// The scene pauses off-screen and in hidden tabs, and draws a single still frame for prefers-reduced-motion.
const host = ref<HTMLDivElement | null>(null)
const ready = ref(false)
let dispose: (() => void) | undefined

onMounted(async () => {
  await nextTick() // .client components render their template only after mounting.
  const el = host.value
  if (!el) return
  const reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches
  const THREE = await import('three')
  const { RoomEnvironment } = await import('three/examples/jsm/environments/RoomEnvironment.js')

  let renderer: InstanceType<typeof THREE.WebGLRenderer>
  try {
    renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true, powerPreference: 'low-power' })
  } catch (e) {
    console.info('3D scene off: WebGL unavailable', e) // The gradient hero and the floating cards are enough.
    return
  }
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2))
  renderer.toneMapping = THREE.ACESFilmicToneMapping
  renderer.outputColorSpace = THREE.SRGBColorSpace
  el.appendChild(renderer.domElement)

  const scene = new THREE.Scene()
  const pmrem = new THREE.PMREMGenerator(renderer)
  scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture
  const camera = new THREE.PerspectiveCamera(35, 1, 0.1, 100)
  camera.position.set(0, 0, 9)

  scene.add(new THREE.HemisphereLight(0xd3efe9, 0x0a2e3b, 0.9))
  const key = new THREE.DirectionalLight(0xffffff, 1.6)
  key.position.set(-3, 4, 5)
  scene.add(key)
  const rim = new THREE.PointLight(0x16a08a, 30, 20)
  rim.position.set(3, -1, -2)
  scene.add(rim)

  const rig = new THREE.Group()
  scene.add(rig)

  // Tooth: a molar outline extruded with a deep bevel, which gives the soft, rounded "icon" look.
  const tooth = new THREE.Shape()
  tooth.moveTo(-0.95, 0.35)
  tooth.bezierCurveTo(-1.1, 0.9, -0.75, 1.25, -0.4, 1.15)
  tooth.bezierCurveTo(-0.2, 1.1, -0.1, 1.0, 0, 1.0)
  tooth.bezierCurveTo(0.1, 1.0, 0.2, 1.1, 0.4, 1.15)
  tooth.bezierCurveTo(0.75, 1.25, 1.1, 0.9, 0.95, 0.35)
  tooth.bezierCurveTo(0.85, -0.1, 0.75, -0.5, 0.6, -1.0)
  tooth.bezierCurveTo(0.5, -1.3, 0.3, -1.25, 0.28, -0.95)
  tooth.bezierCurveTo(0.22, -0.6, 0.15, -0.35, 0, -0.35)
  tooth.bezierCurveTo(-0.15, -0.35, -0.22, -0.6, -0.28, -0.95)
  tooth.bezierCurveTo(-0.3, -1.25, -0.5, -1.3, -0.6, -1.0)
  tooth.bezierCurveTo(-0.75, -0.5, -0.85, -0.1, -0.95, 0.35)
  const toothGeo = new THREE.ExtrudeGeometry(tooth, {
    depth: 0.45, bevelEnabled: true, bevelThickness: 0.32, bevelSize: 0.24, bevelSegments: 14, curveSegments: 56,
  })
  toothGeo.center()
  const toothMesh = new THREE.Mesh(toothGeo, new THREE.MeshPhysicalMaterial({
    color: 0xf8fcfb, roughness: 0.16, clearcoat: 1, clearcoatRoughness: 0.08, sheen: 0.4, sheenColor: new THREE.Color(0xd3efe9),
  }))
  rig.add(toothMesh)

  // Shield frame behind the tooth: an outline with an inner hole, in polished teal.
  const shieldPath = (s: number) => {
    const p = new THREE.Shape()
    p.moveTo(0, 1.85 * s)
    p.bezierCurveTo(0.6 * s, 1.55 * s, 1.1 * s, 1.5 * s, 1.6 * s, 1.45 * s)
    p.bezierCurveTo(1.6 * s, 0.4 * s, 1.55 * s, -0.9 * s, 0, -2.0 * s)
    p.bezierCurveTo(-1.55 * s, -0.9 * s, -1.6 * s, 0.4 * s, -1.6 * s, 1.45 * s)
    p.bezierCurveTo(-1.1 * s, 1.5 * s, -0.6 * s, 1.55 * s, 0, 1.85 * s)
    return p
  }
  const frame = shieldPath(1.18)
  frame.holes.push(shieldPath(1.0))
  const shieldGeo = new THREE.ExtrudeGeometry(frame, {
    depth: 0.2, bevelEnabled: true, bevelThickness: 0.08, bevelSize: 0.06, bevelSegments: 6, curveSegments: 48,
  })
  shieldGeo.center()
  const shield = new THREE.Mesh(shieldGeo, new THREE.MeshPhysicalMaterial({ color: 0x12806f, metalness: 0.55, roughness: 0.22, clearcoat: 0.6 }))
  shield.position.set(0, 0.05, -0.55)
  rig.add(shield)

  const ringMat = new THREE.MeshStandardMaterial({ color: 0xd8b26e, metalness: 1, roughness: 0.25 })
  const ring = new THREE.Mesh(new THREE.TorusGeometry(2.75, 0.035, 24, 220), ringMat)
  ring.rotation.set(1.15, 0.25, 0)
  rig.add(ring)
  const ring2 = new THREE.Mesh(new THREE.TorusGeometry(3.15, 0.018, 16, 220), new THREE.MeshStandardMaterial({ color: 0x16a08a, metalness: 0.8, roughness: 0.3 }))
  ring2.rotation.set(1.35, -0.4, 0.3)
  rig.add(ring2)

  // Small spheres riding the rings.
  const beads: { mesh: InstanceType<typeof THREE.Mesh>; ring: InstanceType<typeof THREE.Mesh>; r: number; speed: number; phase: number }[] = []
  const beadGeo = new THREE.SphereGeometry(1, 32, 32)
  for (const [i, color] of [0xd8b26e, 0x16a08a, 0xffffff, 0xd8b26e].entries()) {
    const mesh = new THREE.Mesh(beadGeo, new THREE.MeshPhysicalMaterial({ color, metalness: 0.4, roughness: 0.2, clearcoat: 1 }))
    mesh.scale.setScalar(i % 2 ? 0.09 : 0.13)
    const onRing = i % 2 ? ring2 : ring
    beads.push({ mesh, ring: onRing, r: i % 2 ? 3.15 : 2.75, speed: 0.35 + i * 0.08, phase: i * 1.7 })
    onRing.add(mesh)
  }

  // Particles in a loose shell around the scene.
  const count = 420
  const pos = new Float32Array(count * 3)
  for (let i = 0; i < count; i++) {
    const r = 3.4 + Math.random() * 2.6
    const t = Math.random() * Math.PI * 2
    const u = Math.random() * 2 - 1
    pos.set([r * Math.sqrt(1 - u * u) * Math.cos(t), r * u * 0.7, r * Math.sqrt(1 - u * u) * Math.sin(t) - 1.5], i * 3)
  }
  const dustGeo = new THREE.BufferGeometry()
  dustGeo.setAttribute('position', new THREE.BufferAttribute(pos, 3))
  const dust = new THREE.Points(dustGeo, new THREE.PointsMaterial({ color: 0xbfe7de, size: 0.035, transparent: true, opacity: 0.75, depthWrite: false }))
  scene.add(dust)

  const resize = () => {
    const { clientWidth: w, clientHeight: h } = el
    if (!w || !h) return
    renderer.setSize(w, h, false)
    camera.aspect = w / h
    camera.position.z = w / h < 0.9 ? 12 : 10.5
    camera.updateProjectionMatrix()
  }
  resize()
  const ro = new ResizeObserver(resize)
  ro.observe(el)

  const pointer = { x: 0, y: 0 }
  const onPointer = (e: PointerEvent) => {
    pointer.x = (e.clientX / window.innerWidth) * 2 - 1
    pointer.y = (e.clientY / window.innerHeight) * 2 - 1
  }
  window.addEventListener('pointermove', onPointer, { passive: true })

  const clock = new THREE.Clock()
  const draw = () => {
    const t = clock.getElapsedTime()
    const scroll = Math.min(window.scrollY / 800, 1.2)
    rig.rotation.y += ((pointer.x * 0.45 + Math.sin(t * 0.4) * 0.25 + scroll * 1.2) - rig.rotation.y) * 0.05
    rig.rotation.x += ((pointer.y * 0.25 + scroll * 0.2) - rig.rotation.x) * 0.05
    rig.position.y = Math.sin(t * 0.9) * 0.12
    toothMesh.rotation.y = Math.sin(t * 0.6) * 0.25
    ring.rotation.z = t * 0.18
    ring2.rotation.z = -t * 0.12
    for (const b of beads) {
      const a = t * b.speed + b.phase
      b.mesh.position.set(Math.cos(a) * b.r, Math.sin(a) * b.r, 0)
    }
    dust.rotation.y = t * 0.03
    renderer.render(scene, camera)
  }

  let frameId = 0
  let visible = true
  const loop = () => {
    draw()
    frameId = requestAnimationFrame(loop)
  }
  const start = () => { if (!frameId && visible && !document.hidden && !reduced) loop() }
  const stop = () => { cancelAnimationFrame(frameId); frameId = 0 }
  const io = new IntersectionObserver(([entry]) => { visible = !!entry?.isIntersecting; if (visible) start(); else stop() })
  io.observe(el)
  const onVisibility = () => (document.hidden ? stop() : start())
  document.addEventListener('visibilitychange', onVisibility)

  draw()
  start()
  ready.value = true

  dispose = () => {
    stop()
    io.disconnect()
    ro.disconnect()
    window.removeEventListener('pointermove', onPointer)
    document.removeEventListener('visibilitychange', onVisibility)
    scene.traverse((o) => {
      const m = o as InstanceType<typeof THREE.Mesh>
      m.geometry?.dispose()
      const mat = m.material
      if (Array.isArray(mat)) mat.forEach((x) => x.dispose())
      else mat?.dispose()
    })
    pmrem.dispose()
    renderer.dispose()
    renderer.domElement.remove()
  }
})

onBeforeUnmount(() => dispose?.())
</script>

<template>
  <div ref="host" class="hero-scene" :class="{ 'is-ready': ready }" aria-hidden="true" />
</template>

<style scoped>
.hero-scene { position: absolute; inset: 0; opacity: 0; transition: opacity 1.2s ease; }
.hero-scene.is-ready { opacity: 1; }
.hero-scene :deep(canvas) { width: 100%; height: 100%; display: block; }
</style>
