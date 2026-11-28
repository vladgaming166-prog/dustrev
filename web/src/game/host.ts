import {
  Color3,
  Color4,
  DefaultRenderingPipeline,
  DirectionalLight,
  Engine,
  FreeCamera,
  HDRCubeTexture,
  HemisphericLight,
  ImageProcessingConfiguration,
  MeshBuilder,
  PBRMaterial,
  PointLight,
  Scene,
  SceneLoader,
  SceneLoaderAnimationGroupLoadingMode,
  ShadowGenerator,
  SSAO2RenderingPipeline,
  Skeleton,
  StandardMaterial,
  Texture,
  TransformNode,
  Vector3,
  WebGPUEngine,
  type AbstractMesh,
  AnimationGroup,
  type AssetContainer,
} from "@babylonjs/core"
import "@babylonjs/loaders/glTF"
import { skinById, weaponById, type WeaponDef } from "../../../shared/content.ts"
import { BotBrain, type Difficulty } from "../../../shared/ai.ts"
import { blankInput, MatchSim, type GameEvent, type InputState, type PublicActor } from "../../../shared/match.ts"
import { eyeHeight, makeGrid, modelUrl, moveBody, type Body, type Collider, type Grid } from "../../../shared/world.ts"
import { loadSettings, playMusic, playSound, type Settings } from "../lib.ts"
import type { NetSnapshot, RoomClient } from "../net.ts"

export type HudState = {
  mode: "boot" | "menu" | "locker" | "play"
  phase: string
  time: number
  countdown: number
  hp: number
  mag: number
  reserve: number
  weapon: string
  kills: number
  deaths: number
  score: string
  feed: string[]
  board: Array<{ name: string; kills: number; deaths: number; team: string }>
  winner: string
  hit: boolean
  paused: boolean
  message: string
  selfId: string
}

type Puppet = { root: TransformNode; weapon: string; idle: AnimationGroup | null; run: AnimationGroup | null; moving: boolean; loading: boolean }

const emptyHud = (): HudState => ({
  mode: "boot", phase: "", time: 0, countdown: 0, hp: 100, mag: 0, reserve: 0, weapon: "",
  kills: 0, deaths: 0, score: "", feed: [], board: [], winner: "", hit: false, paused: false, message: "", selfId: "",
})

function splitUrl(url: string): [string, string] {
  const index = url.lastIndexOf("/")
  return [url.slice(0, index + 1), url.slice(index + 1)]
}

export class GameHost {
  hud: HudState = emptyHud()
  onHud: (hud: HudState) => void = () => undefined
  private engine: Engine | WebGPUEngine | null = null
  private webgpu = false
  private heavy: { dispose: () => void }[] = []
  private renderFailures = 0
  private frames = 0
  private scene: Scene | null = null
  private camera: FreeCamera | null = null
  private shadow: ShadowGenerator | null = null
  private cache = new Map<string, Promise<AssetContainer>>()
  private roots: TransformNode[] = []
  private puppets = new Map<string, Puppet>()
  private view: TransformNode | null = null
  private viewWeapon = ""
  private keys = new Set<string>()
  private yaw = 0
  private pitch = 0
  private spin = 0.4
  private dragging = false
  private loop = 0
  private running = false
  private paused = false
  private lastHud = 0
  private hitUntil = 0
  private feed: string[] = []
  private sim: MatchSim | null = null
  private bot: BotBrain | null = null
  private selfId = ""
  private room: RoomClient | null = null
  private predicted: Body | null = null
  private predictReady = false
  private colliders: Collider[] = []
  private grid: Grid | null = null
  private snapshot: NetSnapshot | null = null
  private casings: Array<{ mesh: TransformNode; vx: number; vy: number; vz: number; life: number }> = []
  private stepClock = 0
  private reported = false
  private generation = 0
  private boundMove: (event: MouseEvent) => void
  private boundDown: (event: MouseEvent) => void
  private boundUp: (event: MouseEvent) => void
  private boundKey: (event: KeyboardEvent) => void
  private boundKeyUp: (event: KeyboardEvent) => void
  private boundLock: () => void

  constructor(private canvas: HTMLCanvasElement) {
    this.boundMove = (event) => this.onMouse(event)
    this.boundDown = (event) => {
      if (this.hud.mode === "locker") this.dragging = true
      if (this.hud.mode === "play") {
        this.canvas.requestPointerLock()
        this.hud.message = ""
      }
      if (event.button === 0) this.keys.add("Mouse0")
      if (event.button === 2) this.keys.add("Mouse2")
    }
    this.boundUp = (event) => {
      this.dragging = false
      if (event.button === 0) this.keys.delete("Mouse0")
      if (event.button === 2) this.keys.delete("Mouse2")
    }
    this.boundKey = (event) => {
      if (event.repeat) return
      this.keys.add(event.code)
      if (event.code === "Escape" && this.hud.mode === "play" && document.pointerLockElement !== this.canvas) {
        this.paused = !this.paused
        this.pushHud(true)
      }
    }
    this.boundKeyUp = (event) => this.keys.delete(event.code)
    this.boundLock = () => {
      if (document.pointerLockElement === this.canvas) return
      this.keys.delete("Mouse0")
      this.keys.delete("Mouse2")
      if (this.hud.mode === "play" && !this.paused) {
        this.paused = true
        this.pushHud(true)
      }
    }
  }

  async start(): Promise<void> {
    this.engine = await this.makeEngine()
    window.addEventListener("mousemove", this.boundMove)
    window.addEventListener("mousedown", this.boundDown)
    window.addEventListener("mouseup", this.boundUp)
    window.addEventListener("keydown", this.boundKey)
    window.addEventListener("keyup", this.boundKeyUp)
    document.addEventListener("pointerlockchange", this.boundLock)
    this.canvas.addEventListener("contextmenu", (event) => event.preventDefault())
  }

  private async makeEngine(): Promise<Engine | WebGPUEngine> {
    // A WebGPU context cannot be replaced on the same canvas, and on some desktop GPUs
    // the first WebGPU frame stays black. WebGL2 is the path that actually draws the maps.
    this.webgpu = false
    try {
      return new Engine(this.canvas, false, {
        stencil: true,
        antialias: false,
        adaptToDeviceRatio: false,
        powerPreference: "high-performance",
        failIfMajorPerformanceCaveat: false,
      })
    } catch (error) {
      console.error(error)
      throw new Error("DustRev could not open a graphics device. Turn on hardware acceleration, or open the game in a current version of Chrome, Edge, or Firefox.")
    }
  }

  private dropHeavy(): void {
    for (const item of this.heavy) {
      try { item.dispose() } catch { /* the effect is already gone */ }
    }
    this.heavy = []
    this.shadow = null
    if (this.scene && !this.scene.isDisposed) this.scene.environmentTexture = null
  }

  private async confirmPicture(): Promise<void> {
    const engine = this.engine
    const scene = this.scene
    if (!engine || !scene || scene.isDisposed || this.heavy.length === 0) return
    try {
      const x = Math.max(0, Math.floor(engine.getRenderWidth() * 0.5))
      const y = Math.max(0, Math.floor(engine.getRenderHeight() * 0.22))
      const pixels = await engine.readPixels(x, y, 1, 1)
      if (this.scene !== scene || scene.isDisposed) return
      const bytes = pixels instanceof Uint8Array ? pixels : new Uint8Array(pixels.buffer, pixels.byteOffset, 4)
      if (bytes[0] + bytes[1] + bytes[2] < 18) this.dropHeavy()
    } catch (error) {
      console.warn("Frame check skipped.", error)
    }
  }

  async showMenu(): Promise<void> {
    if (!await this.bootScene("menu")) return
    const generation = this.generation
    const scene = this.scene!
    await this.placeDiorama(scene, generation, true)
    if (generation !== this.generation) return
    playMusic("music_menu")
    this.hud = { ...emptyHud(), mode: "menu" }
    this.pushHud(true)
  }

  async showLocker(skin: string, weapon: string): Promise<void> {
    if (!await this.bootScene("locker")) return
    const generation = this.generation
    const scene = this.scene!
    if (generation !== this.generation) return
    const camera = this.camera!
    camera.position.set(0, 1.35, 2.4)
    camera.setTarget(new Vector3(0, 1.05, 0))
    const operator = await this.spawnCharacter(scene, skin, new Vector3(-0.7, 0, 0), 0.4)
    if (generation !== this.generation || scene.isDisposed) return
    this.roots.push(operator.root)
    const gun = await this.spawnModel(scene, weaponById(weapon).model, new Vector3(-1.55, 1.05, 0.15), new Vector3(0.1, -0.6, 0), 1.5)
    if (generation !== this.generation || scene.isDisposed) return
    gun.name = "locker-gun"
    this.roots.push(gun)
    this.spin = 0.6
    playMusic("music_menu")
    this.hud = { ...emptyHud(), mode: "locker", weapon }
    this.pushHud(true)
  }

  async playOffline(options: { map: string; difficulty: Difficulty; name: string; skin: string; primary: string; secondary: string }): Promise<void> {
    try {
    if (!await this.bootScene("play", options.map)) return
    const sim = new MatchSim(options.map, "duel")
    const player = sim.addActor("player", options.name || "OPERATOR", options.primary, options.secondary, options.skin, true)
    sim.addActor("revenant", "REVENANT", "ar_mk2", "pistol_viper", "neon_edge")
    this.sim = sim
    this.colliders = sim.map.colliders
    this.grid = makeGrid(sim.map)
    this.bot = new BotBrain(options.difficulty)
    this.selfId = player.id
    this.yaw = player.yaw
    this.pitch = 0
    this.predicted = null
    this.snapshot = null
    this.room = null
    this.reported = false
    this.paused = false
    playMusic("music_arena")
    this.hud = { ...emptyHud(), mode: "play", selfId: player.id, message: "Click the view to capture the mouse." }
    this.pushHud(true)
    } catch (error) {
      console.error(error)
      this.hud = { ...emptyHud(), mode: "menu", message: "The arena failed to load." }
      this.pushHud(true)
    }
  }

  async playOnline(room: RoomClient, selfId: string, map: string): Promise<void> {
    if (!await this.bootScene("play", map)) return
    this.room = room
    this.selfId = selfId
    this.sim = null
    this.bot = null
    this.predicted = { x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, grounded: true, crouch: 0 }
    this.predictReady = false
    this.snapshot = null
    this.reported = false
    this.paused = false
    const previous = room.onSnapshot
    room.onSnapshot = (snapshot, events) => {
      previous(snapshot, events)
      this.snapshot = snapshot
      this.applyEvents(events as GameEvent[])
    }
    playMusic("music_arena")
    this.hud = { ...emptyHud(), mode: "play", selfId, message: "Click the view to capture the mouse." }
    this.pushHud(true)
  }

  leave(): void {
    this.paused = false
    this.room = null
    this.sim = null
    document.exitPointerLock()
    void this.showMenu()
  }

  resume(): void {
    this.paused = false
    this.canvas.requestPointerLock()
    this.pushHud(true)
  }

  dispose(): void {
    this.running = false
    cancelAnimationFrame(this.loop)
    window.removeEventListener("mousemove", this.boundMove)
    window.removeEventListener("mousedown", this.boundDown)
    window.removeEventListener("mouseup", this.boundUp)
    window.removeEventListener("keydown", this.boundKey)
    window.removeEventListener("keyup", this.boundKeyUp)
    document.removeEventListener("pointerlockchange", this.boundLock)
    this.scene?.dispose()
    this.engine?.dispose()
  }

  private async bootScene(mode: HudState["mode"], mapId = ""): Promise<boolean> {
    if (!this.engine) return false
    const generation = ++this.generation
    this.running = false
    cancelAnimationFrame(this.loop)
    this.cache.clear()
    this.puppets.clear()
    this.casings = []
    this.view = null
    this.viewWeapon = ""
    this.scene?.dispose()
    const scene = new Scene(this.engine)
    scene.ambientColor = new Color3(0.28, 0.28, 0.26)
    scene.clearColor = new Color4(0.11, 0.12, 0.12, 1)
    scene.fogMode = Scene.FOGMODE_EXP2
    scene.fogDensity = mapId === "neon" ? 0.006 : 0.008
    scene.fogColor = mapId === "neon" ? new Color3(0.07, 0.1, 0.09) : new Color3(0.16, 0.15, 0.13)
    scene.collisionsEnabled = false
    const camera = new FreeCamera("camera", new Vector3(0, 1.6, 5), scene)
    camera.minZ = 0.04
    camera.fov = (loadSettings().fov * Math.PI) / 180
    this.camera = camera
    this.scene = scene
    const hemi = new HemisphericLight("sky", new Vector3(0.2, 1, 0.3), scene)
    hemi.intensity = 0.9
    hemi.groundColor = new Color3(0.08, 0.08, 0.07)
    const sun = new DirectionalLight("sun", new Vector3(-0.4, -1, -0.25), scene)
    sun.position = new Vector3(18, 28, 12)
    sun.intensity = mapId === "neon" ? 1.35 : 1.8
    try {
      const hdr = new HDRCubeTexture("/assets/hdri/workshop.hdr", scene, 256, false, true, false, true)
      scene.environmentTexture = hdr
      scene.environmentIntensity = mapId === "neon" ? 0.45 : 0.72
    } catch {
      scene.environmentIntensity = 0.4
    }
    const settings = loadSettings()
    const anisotropy = settings.texture === "low" ? 1 : settings.texture === "medium" ? 4 : 16
    scene.onNewTextureAddedObservable.add((texture) => {
      if (texture instanceof Texture) texture.anisotropicFilteringLevel = anisotropy
    })
    this.engine.setHardwareScalingLevel(1 / Math.max(0.5, settings.renderScale))
    this.heavy = []
    this.renderFailures = 0
    this.frames = 0
    if (settings.shadows && !this.webgpu) {
      try {
        const shadow = new ShadowGenerator(Math.min(settings.shadowSize, 2048), sun)
        shadow.usePercentageCloserFiltering = true
        shadow.filteringQuality = ShadowGenerator.QUALITY_MEDIUM
        this.shadow = shadow
        this.heavy.push(shadow)
      } catch (error) {
        console.warn("Shadows disabled.", error)
        this.shadow = null
      }
    } else this.shadow = null
    try {
      const pipe = new DefaultRenderingPipeline("pipe", true, scene, [camera])
      pipe.samples = 1
      pipe.bloomEnabled = settings.bloom > 0 && !this.webgpu
      pipe.bloomWeight = settings.bloom
      pipe.bloomThreshold = 0.75
      pipe.fxaaEnabled = settings.aa && !this.webgpu
      pipe.imageProcessing.toneMappingEnabled = true
      pipe.imageProcessing.toneMappingType = ImageProcessingConfiguration.TONEMAPPING_ACES
      pipe.imageProcessing.exposure = 1.25
      pipe.imageProcessing.contrast = 1.04
      this.heavy.push(pipe)
      if (settings.ao && !this.webgpu) {
        const ssao = new SSAO2RenderingPipeline("ssao", scene, { ssaoRatio: 0.5, blurRatio: 0.5 }, [camera], false)
        ssao.radius = 1.4
        ssao.totalStrength = 0.85
        ssao.base = 0.08
        this.heavy.push(ssao)
      }
    } catch (error) {
      console.warn("Rendering pipeline fell back.", error)
      this.dropHeavy()
    }
    if (mapId) {
      const probe = new MatchSim(mapId, "duel")
      this.colliders = probe.map.colliders
      this.grid = makeGrid(probe.map)
      await this.buildMap(scene, probe)
    }
    if (generation !== this.generation || scene.isDisposed) return false
    this.hud = { ...this.hud, mode }
    this.running = true
    const tick = (now: number) => {
      if (!this.running || !this.scene) return
      const limit = loadSettings().fpsLimit
      if (limit > 0 && now - this.stepClock < 1000 / limit) {
        this.loop = requestAnimationFrame(tick)
        return
      }
      const dt = Math.min(0.05, (now - this.stepClock) / 1000 || 0.016)
      this.stepClock = now
      try {
        this.frame(dt)
        this.scene.render()
        this.renderFailures = 0
        this.frames += 1
        if (this.frames === 24) void this.confirmPicture()
      } catch (error) {
        this.renderFailures += 1
        console.error(error)
        if (this.renderFailures === 1) this.dropHeavy()
      }
      this.loop = requestAnimationFrame(tick)
    }
    this.stepClock = performance.now()
    this.loop = requestAnimationFrame(tick)
    return true
  }

  private async placeDiorama(scene: Scene, generation: number, menu: boolean): Promise<void> {
    if (generation !== this.generation || scene.isDisposed) return
    const camera = this.camera!
    camera.position.set(1.6, 1.55, 4.2)
    camera.setTarget(new Vector3(0, 1.15, 0))
    const floor = await this.spawnModel(scene, modelUrl("floor-large"), new Vector3(0, 0, 0), Vector3.Zero(), 4)
    if (generation !== this.generation || scene.isDisposed) return
    this.roots.push(floor)
    const wall = await this.spawnModel(scene, modelUrl("structure-wall"), new Vector3(0, 0, -2.2), new Vector3(0, Math.PI, 0), 1)
    if (generation !== this.generation || scene.isDisposed) return
    this.roots.push(wall)
    const machine = await this.spawnModel(scene, modelUrl("machine"), new Vector3(2.2, 0, -0.4), new Vector3(0, -0.6, 0), 1)
    if (generation !== this.generation || scene.isDisposed) return
    this.roots.push(machine)
    if (menu) {
      const operator = await this.spawnCharacter(scene, "night_ops", new Vector3(-0.35, 0, 0.2), 0.35)
      if (generation !== this.generation || scene.isDisposed) return
      this.roots.push(operator.root)
      const rifle = await this.spawnModel(scene, weaponById("sniper_longbow").model, new Vector3(0.85, 1.05, 0.4), new Vector3(0, 1.1, 0.1), 1)
      this.roots.push(rifle)
      scene.onBeforeRenderObservable.add(() => {
        const t = performance.now() / 1000
        camera.position.x = 1.5 + Math.sin(t * 0.18) * 0.35
        camera.position.y = 1.5 + Math.sin(t * 0.11) * 0.05
        camera.setTarget(new Vector3(0, 1.15, 0))
      })
    }
  }

  private async buildMap(scene: Scene, sim: MatchSim): Promise<void> {
    const ground = MeshBuilder.CreateGround("ground", { width: sim.map.maxX - sim.map.minX + 16, height: sim.map.maxZ - sim.map.minZ + 16 }, scene)
    const groundMaterial = new PBRMaterial("ground-material", scene)
    const folder = sim.map.id === "neon" ? "metal" : "concrete"
    const albedo = new Texture(`/assets/textures/${folder}/diff.jpg`, scene)
    albedo.uScale = 18
    albedo.vScale = 18
    groundMaterial.albedoTexture = albedo
    const normal = new Texture(`/assets/textures/${folder}/nor.jpg`, scene)
    normal.uScale = 18
    normal.vScale = 18
    groundMaterial.bumpTexture = normal
    if (folder === "metal") {
      const metal = new Texture("/assets/textures/metal/metal.jpg", scene)
      metal.uScale = 18
      metal.vScale = 18
      groundMaterial.metallicTexture = metal
      groundMaterial.useMetallnessFromMetallicTextureBlue = true
      groundMaterial.useRoughnessFromMetallicTextureGreen = true
    } else groundMaterial.roughness = 0.92
    groundMaterial.metallic = folder === "metal" ? 0.8 : 0.04
    ground.material = groundMaterial
    ground.position.y = 0
    ground.receiveShadows = Boolean(this.shadow)
    ground.isPickable = false
    let casters = 0
    const groups = new Map<string, typeof sim.map.pieces>()
    for (const piece of sim.map.pieces) {
      const list = groups.get(piece.model) ?? []
      list.push(piece)
      groups.set(piece.model, list)
    }
    for (const [model, pieces] of groups) {
      const url = modelUrl(model)
      let container: AssetContainer
      try {
        container = await this.container(scene, url)
      } catch (error) {
        console.warn(`Skipped ${model}`, error)
        continue
      }
      if (scene.isDisposed) return
      for (const piece of pieces) {
        const placed = container.instantiateModelsToScene((name) => `${name}_${piece.x}_${piece.z}`, false)
        const root = placed.rootNodes[0] as TransformNode | undefined
        if (!root) continue
        root.position.set(piece.x, piece.y, piece.z)
        root.rotation = new Vector3(0, piece.yaw, 0)
        root.scaling.setAll(piece.scale)
        root.computeWorldMatrix(true)
        const meshes = root.getChildMeshes(false)
        for (const mesh of meshes) {
          mesh.computeWorldMatrix(true)
          mesh.isPickable = false
          mesh.freezeWorldMatrix()
          if (this.shadow && casters < 48 && piece.solid) {
            this.shadow.addShadowCaster(mesh)
            casters += 1
          }
          mesh.receiveShadows = Boolean(this.shadow)
        }
        this.roots.push(root)
      }
    }
  }

  private frame(dt: number): void {
    const scene = this.scene
    const camera = this.camera
    if (!scene || !camera) return
    if (document.pointerLockElement === this.canvas && this.hud.message) this.hud.message = ""
    if (this.hud.mode === "locker") {
      const gun = scene.getTransformNodeByName("locker-gun")
      if (gun) gun.rotation.y = this.spin
      return
    }
    if (this.hud.mode !== "play") return
    const settings = loadSettings()
    const input = this.readInput(settings)
    if (this.sim && !this.paused) {
      const grid = this.grid ?? makeGrid(this.sim.map)
      if (this.bot) this.sim.setInput("revenant", this.bot.think(this.sim, "revenant", grid, dt))
      this.sim.setInput(this.selfId, input)
      this.sim.step(dt)
      this.applyEvents(this.sim.consumeEvents())
      const self = this.sim.actors.get(this.selfId)
      if (self) this.placeCamera(camera, self.x, self.y, self.z, self.crouch, input, settings)
      this.syncActors([...this.sim.actors.values()].map((actor) => this.publicFrom(actor)))
      const view = this.sim.actors.get(this.selfId)
      this.syncView(Boolean(view?.alive), view ? weaponById(view.slot === 0 ? view.primary : view.secondary).id : "", view?.aim || 0, (view?.reloadLeft || 0) > 0, view?.inspect || 0)
      if (this.sim.phase === "end") {
        const self = this.sim.actors.get(this.selfId)
        this.finishLocal(this.sim.winner === self?.team || this.sim.winner === this.selfId, self?.kills || 0, self?.deaths || 0, this.sim.elapsed)
      }
      this.publish(this.sim.snapshot())
    } else if (this.snapshot && this.predicted) {
      const self = this.snapshot.actors.find((actor) => actor.id === this.selfId)
      if (self && !this.predictReady) {
        this.predicted.x = self.x
        this.predicted.y = self.y
        this.predicted.z = self.z
        this.yaw = self.yaw
        this.predictReady = true
      }
      if (!this.paused) {
        moveBody(this.predicted, input.wishX, input.wishZ, input.yaw, input.sprint && !input.aim, input.jump, input.crouch, dt, this.colliders)
        this.room?.send({ type: "input", input })
      }
      if (self && this.predicted) {
        const error = Math.hypot(self.x - this.predicted.x, self.z - this.predicted.z)
        if (error > 1.35) {
          this.predicted.x = self.x
          this.predicted.y = self.y
          this.predicted.z = self.z
          this.predicted.vx = 0
          this.predicted.vz = 0
        }
        this.placeCamera(camera, this.predicted.x, self.alive ? this.predicted.y : self.y, this.predicted.z, self.crouch, input, settings)
      }
      this.syncActors(this.snapshot.actors as PublicActor[])
      this.syncView(self?.alive ?? false, self?.weapon || "", self?.aim || 0, Boolean(self?.reload), 0)
      if (this.snapshot.phase === "end") {
        const won = this.snapshot.winner === self?.team || this.snapshot.winner === this.selfId
        this.finishLocal(won, self?.kills || 0, self?.deaths || 0, 300 - this.snapshot.time)
      }
      this.publish(this.snapshot)
    }
    for (const casing of this.casings) {
      casing.life -= dt
      casing.vy -= 12 * dt
      casing.mesh.position.x += casing.vx * dt
      casing.mesh.position.y += casing.vy * dt
      casing.mesh.position.z += casing.vz * dt
      if (casing.life <= 0) casing.mesh.dispose()
    }
    this.casings = this.casings.filter((casing) => casing.life > 0)
    if (performance.now() - this.lastHud > 100) this.pushHud(false)
  }

  private publicFrom(actor: { id: string; name: string; team: string; x: number; y: number; z: number; yaw: number; pitch: number; crouch: number; vx: number; vz: number; hp: number; alive: boolean; kills: number; deaths: number; skin: string; aim: number; slot: number; primary: string; secondary: string; mags: number[]; reserves: number[]; reloadLeft: number }): PublicActor {
    const weapon = weaponById(actor.slot === 0 ? actor.primary : actor.secondary)
    return {
      id: actor.id, name: actor.name, team: actor.team as PublicActor["team"], x: actor.x, y: actor.y, z: actor.z,
      yaw: actor.yaw, pitch: actor.pitch, crouch: actor.crouch, vx: actor.vx, vz: actor.vz, hp: actor.hp, alive: actor.alive,
      kills: actor.kills, deaths: actor.deaths, weapon: weapon.id, mag: actor.mags[actor.slot], reserve: actor.reserves[actor.slot],
      aim: actor.aim, ready: true, host: actor.id === this.selfId, skin: actor.skin, reload: actor.reloadLeft > 0,
    }
  }

  private placeCamera(camera: FreeCamera, x: number, y: number, z: number, crouch: number, input: InputState, settings: Settings): void {
    const eye = eyeHeight(crouch)
    const shake = settings.shake && this.hitUntil > performance.now() ? Math.sin(performance.now() * 0.08) * 0.02 : 0
    camera.position.set(x, y + eye, z)
    camera.rotation.set(this.pitch + shake, this.yaw, 0)
    const ads = input.aim ? weaponById(this.viewWeapon || "ar_mk2").adsFov : settings.fov
    const target = (ads * Math.PI) / 180
    camera.fov += (target - camera.fov) * 0.15
  }

  private async syncActors(actors: PublicActor[]): Promise<void> {
    const scene = this.scene
    if (!scene) return
    const seen = new Set<string>()
    for (const actor of actors) {
      seen.add(actor.id)
      if (actor.id === this.selfId) continue
      let puppet = this.puppets.get(actor.id)
      if (!puppet) {
        const pending = new TransformNode(`actor-${actor.id}`, scene)
        puppet = { root: pending, weapon: "", idle: null, run: null, moving: false, loading: true }
        this.puppets.set(actor.id, puppet)
        const token = puppet
        void this.spawnCharacter(scene, actor.skin, new Vector3(actor.x, actor.y, actor.z), actor.yaw).then((spawned) => {
          if (this.puppets.get(actor.id) !== token) {
            spawned.root.dispose()
            return
          }
          pending.dispose()
          token.root = spawned.root
          token.idle = spawned.idle
          token.run = spawned.run
          token.loading = false
        })
      }
      if (puppet.loading) continue
      puppet.root.position.set(actor.x, actor.y, actor.z)
      puppet.root.rotation.y = actor.yaw
      puppet.root.setEnabled(actor.alive)
      const moving = Math.hypot(actor.vx, actor.vz) > 0.4
      if (moving !== puppet.moving) {
        puppet.moving = moving
        puppet.idle?.stop()
        puppet.run?.stop()
        ;(moving ? puppet.run : puppet.idle)?.start(true)
      }
      if (puppet.weapon !== actor.weapon) {
        const weaponId = actor.weapon
        puppet.weapon = weaponId
        const old = puppet.root.getChildTransformNodes(false).find((node) => node.name.startsWith("held-"))
        old?.dispose()
        void this.spawnModel(scene, weaponById(weaponId).model, new Vector3(0.22, 1.05, 0.28), new Vector3(0.1, 1.2, 0), 0.85).then((held) => {
          if (puppet?.weapon !== weaponId) {
            held.dispose()
            return
          }
          held.name = `held-${weaponId}`
          held.parent = puppet.root
        })
      }
    }
    for (const [id, puppet] of this.puppets) {
      if (!seen.has(id)) {
        puppet.root.dispose()
        this.puppets.delete(id)
      }
    }
  }

  private syncView(alive: boolean, weaponId: string, aim: number, reload: boolean, inspect: number): void {
    const scene = this.scene
    const camera = this.camera
    if (!scene || !camera) return
    if (!alive) {
      this.view?.setEnabled(false)
      return
    }
    if (this.viewWeapon !== weaponId) {
      const weapon = weaponById(weaponId)
      this.viewWeapon = weapon.id
      void this.spawnModel(scene, weapon.model, new Vector3(...weapon.viewPos), new Vector3(...weapon.viewRot), weapon.viewScale).then((model) => {
        if (this.viewWeapon !== weapon.id || !this.camera) {
          model.dispose()
          return
        }
        this.view?.dispose()
        this.view = new TransformNode("viewmodel", scene)
        this.view.parent = this.camera
        model.parent = this.view
      })
    }
    if (!this.view) return
    this.view.setEnabled(true)
    const inspectTurn = inspect > 0 ? Math.sin(inspect * 3) : 0
    this.view.position.set(-0.05 * aim, -0.04 * aim, 0.08 * aim)
    this.view.rotation.set((reload ? 0.55 : 0) + inspectTurn * 0.25, inspectTurn * 0.4, 0)
  }

  private publish(snapshot: { phase: string; time: number; countdown: number; winner: string; actors: Array<PublicActor | NetSnapshot["actors"][number]> }): void {
    const self = snapshot.actors.find((actor) => actor.id === this.selfId)
    const ally = self?.team
    const a = snapshot.actors.filter((actor) => actor.team === "A").reduce((sum, actor) => sum + actor.kills, 0)
    const b = snapshot.actors.filter((actor) => actor.team === "B").reduce((sum, actor) => sum + actor.kills, 0)
    const score = self && self.team !== "F" ? `${a} — ${b}` : `${self?.kills ?? 0} / 10`
    this.hud = {
      ...this.hud,
      mode: "play",
      phase: snapshot.phase,
      time: snapshot.time,
      countdown: snapshot.countdown,
      hp: self?.hp ?? 0,
      mag: self?.mag ?? 0,
      reserve: self?.reserve ?? 0,
      weapon: self ? weaponById(self.weapon).name : "",
      kills: self?.kills ?? 0,
      deaths: self?.deaths ?? 0,
      score,
      feed: this.feed.slice(-5),
      board: snapshot.actors.map((actor) => ({ name: actor.name, kills: actor.kills, deaths: actor.deaths, team: actor.team })),
      winner: snapshot.phase === "end" ? this.winnerLabel(snapshot.winner, snapshot.actors, ally || "") : "",
      hit: this.hitUntil > performance.now(),
      paused: this.paused,
      selfId: this.selfId,
    }
  }

  private winnerLabel(winner: string, actors: Array<{ id: string; name: string }>, team: string): string {
    if (!winner || winner === "draw") return "Draw"
    if (winner === "A" || winner === "B") return winner === team ? "Victory" : "Defeat"
    return winner === this.selfId ? "Victory" : `${actors.find((actor) => actor.id === winner)?.name || "Opponent"} wins`
  }

  private finishLocal(win: boolean, kills: number, deaths: number, seconds: number): void {
    if (this.reported) return
    this.reported = true
    window.dispatchEvent(new CustomEvent("dustrev-match", { detail: { win, kills, deaths, seconds } }))
  }

  private applyEvents(events: GameEvent[]): void {
    for (const event of events) {
      if (event.kind === "shot") {
        const weapon = weaponById(event.weapon)
        if (event.shooter === this.selfId) {
          playSound(weapon.sound, "weapons")
          this.kick(weapon)
          this.flash(new Vector3(event.x, event.y, event.z))
          this.eject(event)
        } else playSound(weapon.sound, "weapons")
      } else if (event.kind === "impact") {
        const surface = event.impacts[0]?.surface || "concrete"
        playSound(surface === "glass" ? "impact_glass" : surface === "metal" ? "impact_metal" : "impact_concrete", "sfx")
        for (const impact of event.impacts.slice(0, 4)) this.spark(impact.x, impact.y, impact.z)
      } else if (event.kind === "hit" && event.victim === this.selfId) {
        this.hitUntil = performance.now() + 180
        playSound("hit", "sfx")
      } else if (event.kind === "hit" && event.shooter === this.selfId) {
        playSound(event.head ? "headshot" : "hit", "sfx")
      } else if (event.kind === "kill") {
        playSound("elimination", "sfx")
        const names = this.sim ? [...this.sim.actors.values()] : this.snapshot?.actors || []
        const shooter = names.find((actor) => actor.id === event.shooter)?.name || "Unknown"
        const victim = names.find((actor) => actor.id === event.victim)?.name || "Unknown"
        this.feed.push(`${shooter} eliminated ${victim}`)
      }
    }
  }

  private kick(weapon: WeaponDef): void {
    const index = Math.floor(Math.random() * weapon.recoilPitch.length)
    this.pitch = Math.max(-1.15, this.pitch - weapon.recoilPitch[index] * 0.012)
    this.yaw += (weapon.recoilYaw[index] || 0) * 0.01
  }

  private flash(position: Vector3): void {
    const scene = this.scene
    if (!scene) return
    const light = new PointLight("muzzle", position, scene)
    light.diffuse = new Color3(1, 0.82, 0.45)
    light.intensity = 12
    light.range = 7
    window.setTimeout(() => light.dispose(), 45)
  }

  private spark(x: number, y: number, z: number): void {
    const scene = this.scene
    if (!scene) return
    const mesh = MeshBuilder.CreateSphere("spark", { diameter: 0.08, segments: 4 }, scene)
    mesh.position.set(x, y, z)
    mesh.isPickable = false
    const material = new StandardMaterial("sparkmat", scene)
    material.emissiveColor = new Color3(1, 0.75, 0.35)
    material.disableLighting = true
    mesh.material = material
    window.setTimeout(() => mesh.dispose(), 120)
  }

  private eject(event: Extract<GameEvent, { kind: "shot" }>): void {
    const scene = this.scene
    if (!scene) return
    const mesh = MeshBuilder.CreateCylinder("casing", { height: 0.04, diameter: 0.012, tessellation: 6 }, scene)
    mesh.position.set(event.x + 0.18, event.y - 0.12, event.z)
    mesh.isPickable = false
    const material = new StandardMaterial("brass", scene)
    material.diffuseColor = new Color3(0.82, 0.66, 0.28)
    mesh.material = material
    this.casings.push({ mesh, vx: 1.4, vy: 1.6, vz: 0.4, life: 1.3 })
    playSound("casing", "weapons")
  }

  private readInput(settings: Settings): InputState {
    const wishX = (this.keys.has("KeyD") ? 1 : 0) - (this.keys.has("KeyA") ? 1 : 0)
    const wishZ = (this.keys.has("KeyW") ? 1 : 0) - (this.keys.has("KeyS") ? 1 : 0)
    let slot = -1
    if (this.keys.has("Digit1")) slot = 0
    if (this.keys.has("Digit2")) slot = 1
    const input = blankInput()
    input.wishX = wishX
    input.wishZ = wishZ
    input.yaw = this.yaw
    input.pitch = this.pitch
    input.jump = this.keys.has("Space")
    input.crouch = this.keys.has("ControlLeft") || this.keys.has("ControlRight")
    input.sprint = this.keys.has("ShiftLeft") || this.keys.has("ShiftRight")
    input.shoot = this.keys.has("Mouse0")
    input.aim = this.keys.has("Mouse2")
    input.reload = this.keys.has("KeyR")
    input.slot = slot
    input.inspect = this.keys.has("KeyV")
    if (this.keys.has("Digit1")) this.keys.delete("Digit1")
    if (this.keys.has("Digit2")) this.keys.delete("Digit2")
    if (this.keys.has("KeyV")) this.keys.delete("KeyV")
    void settings
    return input
  }

  private onMouse(event: MouseEvent): void {
    if (this.hud.mode === "locker" && this.dragging) {
      this.spin += event.movementX * 0.01
      return
    }
    if (this.hud.mode !== "play" || this.paused || document.pointerLockElement !== this.canvas) return
    const settings = loadSettings()
    const sense = 0.0022 * settings.sensitivity
    this.yaw += event.movementX * sense
    this.pitch = Math.max(-1.15, Math.min(1.15, this.pitch + event.movementY * sense))
  }

  private pushHud(force: boolean): void {
    if (!force && performance.now() - this.lastHud < 90) return
    this.lastHud = performance.now()
    this.onHud({ ...this.hud, feed: [...this.hud.feed], board: [...this.hud.board] })
  }

  private async container(scene: Scene, url: string): Promise<AssetContainer> {
    let pending = this.cache.get(url)
    if (!pending) {
      const [root, file] = splitUrl(url)
      pending = SceneLoader.LoadAssetContainerAsync(root, file, scene).catch((error) => {
        this.cache.delete(url)
        throw error
      })
      this.cache.set(url, pending)
    }
    return pending
  }

  private async spawnModel(scene: Scene, url: string, position: Vector3, rotation: Vector3, scale: number): Promise<TransformNode> {
    const container = await this.container(scene, url)
    const placed = container.instantiateModelsToScene((name) => `${name}_${Math.random().toString(36).slice(2, 7)}`, false)
    const root = (placed.rootNodes[0] as TransformNode | undefined) ?? new TransformNode("empty", scene)
    root.position.copyFrom(position)
    root.rotation.copyFrom(rotation)
    root.scaling.setAll(scale)
    for (const mesh of root.getChildMeshes(false)) mesh.isPickable = false
    return root
  }

  private async spawnCharacter(scene: Scene, skinId: string, position: Vector3, yaw: number): Promise<{ root: TransformNode; idle: AnimationGroup | null; run: AnimationGroup | null }> {
    const container = await this.container(scene, "/assets/models/character/operator.glb")
    const suffix = Math.random().toString(36).slice(2, 7)
    const placed = container.instantiateModelsToScene((name) => `${name}__${suffix}`, false)
    const root = (placed.rootNodes[0] as TransformNode | undefined) ?? new TransformNode("operator", scene)
    root.scaling.setAll(1)
    root.position.set(0, 0, 0)
    root.computeWorldMatrix(true)
    let minY = Infinity
    let maxY = -Infinity
    for (const mesh of root.getChildMeshes(false)) {
      if (mesh.getTotalVertices() <= 0) continue
      mesh.computeWorldMatrix(true)
      const box = mesh.getBoundingInfo().boundingBox
      minY = Math.min(minY, box.minimumWorld.y)
      maxY = Math.max(maxY, box.maximumWorld.y)
    }
    const height = Math.max(0.2, maxY - minY)
    const scale = 1.78 / height
    root.scaling.setAll(scale)
    root.computeWorldMatrix(true)
    minY = Infinity
    for (const mesh of root.getChildMeshes(false)) {
      if (mesh.getTotalVertices() <= 0) continue
      mesh.computeWorldMatrix(true)
      minY = Math.min(minY, mesh.getBoundingInfo().boundingBox.minimumWorld.y)
    }
    root.position.set(position.x, position.y - (Number.isFinite(minY) ? minY : 0), position.z)
    root.rotation.y = yaw
    const skin = skinById(skinId)
    const material = new PBRMaterial(`skin-${skinId}-${Math.random()}`, scene)
    material.albedoColor = new Color3(skin.tint[0], skin.tint[1], skin.tint[2])
    material.emissiveColor = new Color3(skin.emissive[0], skin.emissive[1], skin.emissive[2])
    material.metallic = 0.2
    material.roughness = 0.55
    for (const mesh of root.getChildMeshes(false)) {
      mesh.material = material
      mesh.isPickable = false
      if (this.shadow) this.shadow.addShadowCaster(mesh as AbstractMesh)
    }
    const skeleton = placed.skeletons[0]
    const idle = await this.clip(scene, "/assets/models/character/idle.glb", skeleton, "idle")
    const run = await this.clip(scene, "/assets/models/character/run.glb", skeleton, "run")
    idle?.start(true)
    return { root, idle, run }
  }

  private async clip(scene: Scene, url: string, skeleton: Skeleton | undefined, match: string): Promise<AnimationGroup | null> {
    if (!skeleton || scene.isDisposed) return null
    const file = url.slice(url.lastIndexOf("/") + 1)
    const root = url.slice(0, url.lastIndexOf("/") + 1)
    const before = new Set(scene.animationGroups)
    try {
      await SceneLoader.ImportAnimationsAsync(root, file, scene, false, SceneLoaderAnimationGroupLoadingMode.NoSync, (target) => {
        const name = (target as { name?: string }).name
        const bone = skeleton.bones.find((item) => item.name.split("__")[0] === name)
        return bone?.getTransformNode() ?? null
      })
    } catch (error) {
      console.warn("Animation import failed", error)
      return null
    }
    if (scene.isDisposed) return null
    const group = scene.animationGroups.find((item) => !before.has(item) && item.name.toLowerCase().includes(match) && item.targetedAnimations.length)
    if (!group) console.warn(`No ${match} clip matched the operator`)
    return group ?? null
  }
}
