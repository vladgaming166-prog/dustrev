import {
  MATCH_SECONDS,
  PLAYER_HP,
  SCORE_LIMIT,
  assignTeam,
  normalizeRuleset,
  usesTeams,
  weaponById,
  type Ruleset,
  type Team,
  type WeaponDef,
} from "./content.ts"
import { getMap, spawnPoint } from "./maps.ts"
import {
  eyeHeight,
  lookDirection,
  moveBody,
  rayAABB,
  rayWorld,
  type Body,
  type MapData,
  type Vec3,
} from "./world.ts"

export type InputState = {
  wishX: number
  wishZ: number
  yaw: number
  pitch: number
  jump: boolean
  crouch: boolean
  sprint: boolean
  shoot: boolean
  aim: boolean
  reload: boolean
  slot: number
  inspect: boolean
}

export type Actor = Body & {
  id: string
  name: string
  team: Team
  yaw: number
  pitch: number
  hp: number
  alive: boolean
  respawn: number
  kills: number
  deaths: number
  primary: string
  secondary: string
  slot: number
  mags: [number, number]
  reserves: [number, number]
  reloadLeft: number
  wasShoot: boolean
  nextFire: number
  recoil: number
  aim: number
  inspect: number
  invuln: number
  ready: boolean
  host: boolean
  skin: string
}

export type Impact = { x: number; y: number; z: number; surface: string; nx: number; ny: number; nz: number }
export type GameEvent =
  | { id: number; kind: "shot"; shooter: string; weapon: string; x: number; y: number; z: number; dx: number; dy: number; dz: number }
  | { id: number; kind: "impact"; impacts: Impact[]; shooter: string; weapon: string }
  | { id: number; kind: "hit"; shooter: string; victim: string; head: boolean; damage: number }
  | { id: number; kind: "kill"; shooter: string; victim: string }

export type PublicActor = {
  id: string
  name: string
  team: Team
  x: number
  y: number
  z: number
  yaw: number
  pitch: number
  crouch: number
  vx: number
  vz: number
  hp: number
  alive: boolean
  kills: number
  deaths: number
  weapon: string
  mag: number
  reserve: number
  aim: number
  ready: boolean
  host: boolean
  skin: string
  reload: boolean
}

const emptyInput = (): InputState => ({
  wishX: 0, wishZ: 0, yaw: 0, pitch: 0, jump: false, crouch: false, sprint: false,
  shoot: false, aim: false, reload: false, slot: -1, inspect: false,
})

export class MatchSim {
  map: MapData
  ruleset: Ruleset
  actors = new Map<string, Actor>()
  inputs = new Map<string, InputState>()
  time = MATCH_SECONDS
  elapsed = 0
  phase: "countdown" | "live" | "end" = "countdown"
  countdown = 3
  overtime = false
  winner: Team | string | "draw" | "" = ""
  events: GameEvent[] = []
  nextEvent = 1
  scoreLimit = SCORE_LIMIT

  constructor(mapId: string, ruleset: string) {
    this.map = getMap(mapId)
    this.ruleset = normalizeRuleset(ruleset)
  }

  addActor(id: string, name: string, primary: string, secondary: string, skin: string, host = false): Actor {
    const counts = { A: 0, B: 0, F: 0 }
    for (const actor of this.actors.values()) counts[actor.team] += 1
    const team = assignTeam(this.ruleset, counts)
    const spawn = spawnPoint(this.map, team, this.actors.size)
    const primaryWeapon = weaponById(primary)
    const secondaryWeapon = weaponById(secondary)
    const actor: Actor = {
      id, name, team, skin, host,
      x: spawn.x, y: spawn.y, z: spawn.z, vx: 0, vy: 0, vz: 0, grounded: true, crouch: 0,
      yaw: team === "B" ? Math.PI : 0, pitch: 0,
      hp: PLAYER_HP, alive: true, respawn: 0, kills: 0, deaths: 0,
      primary, secondary, slot: 0,
      mags: [primaryWeapon.mag, secondaryWeapon.mag],
      reserves: [primaryWeapon.reserve, secondaryWeapon.reserve],
      reloadLeft: 0, nextFire: 0, recoil: 0, aim: 0, inspect: 0, invuln: 1.4, wasShoot: false,
      ready: false,
    }
    this.actors.set(id, actor)
    this.inputs.set(id, emptyInput())
    return actor
  }

  removeActor(id: string): void {
    this.actors.delete(id)
    this.inputs.delete(id)
  }

  setInput(id: string, input: InputState): void {
    this.inputs.set(id, input)
  }

  weaponOf(actor: Actor): WeaponDef {
    return weaponById(actor.slot === 0 ? actor.primary : actor.secondary)
  }

  step(dt: number): void {
    const stepDt = Math.min(dt, 0.05)
    this.elapsed += stepDt
    if (this.phase === "countdown") {
      this.countdown -= stepDt
      if (this.countdown <= 0) this.phase = "live"
    } else if (this.phase === "live" && !this.overtime) {
      this.time = Math.max(0, this.time - stepDt)
      if (this.time <= 0) this.onTime()
    }
    for (const actor of this.actors.values()) {
      const input = this.inputs.get(actor.id) ?? emptyInput()
      this.stepActor(actor, input, stepDt)
    }
    if (this.phase === "live" && this.scoreReached()) this.finish()
  }

  private stepActor(actor: Actor, input: InputState, dt: number): void {
    if (!actor.alive) {
      actor.respawn -= dt
      if (actor.respawn <= 0 && this.phase !== "end") this.respawn(actor)
      return
    }
    actor.yaw = input.yaw
    actor.pitch = Math.max(-1.2, Math.min(1.2, input.pitch))
    actor.aim += ((input.aim ? 1 : 0) - actor.aim) * Math.min(1, dt * 10)
    actor.inspect = Math.max(0, actor.inspect - dt)
    actor.invuln = Math.max(0, actor.invuln - dt)
    if (input.inspect) actor.inspect = 2.2
    if (input.slot === 0 || input.slot === 1) this.switchSlot(actor, input.slot)
    moveBody(actor, input.wishX, input.wishZ, actor.yaw, input.sprint && actor.aim < 0.5, input.jump, input.crouch, dt, this.map.colliders)
    if (this.phase !== "live") {
      actor.wasShoot = input.shoot
      return
    }
    if (input.reload) this.beginReload(actor)
    if (actor.reloadLeft > 0) {
      actor.reloadLeft -= dt
      if (actor.reloadLeft <= 0) this.finishReload(actor)
      actor.wasShoot = input.shoot
      return
    }
    const weapon = this.weaponOf(actor)
    const pulled = input.shoot && actor.inspect <= 0 && (weapon.automatic || !actor.wasShoot)
    if (pulled && this.elapsed >= actor.nextFire) this.fire(actor, weapon)
    actor.wasShoot = input.shoot
  }

  private switchSlot(actor: Actor, slot: number): void {
    if (actor.slot === slot || actor.reloadLeft > 0) return
    actor.slot = slot
    actor.recoil = 0
    actor.reloadLeft = 0
  }

  private beginReload(actor: Actor): void {
    if (actor.reloadLeft > 0) return
    const weapon = this.weaponOf(actor)
    if (actor.mags[actor.slot] >= weapon.mag || actor.reserves[actor.slot] <= 0) return
    actor.reloadLeft = weapon.reload
  }

  private finishReload(actor: Actor): void {
    const weapon = this.weaponOf(actor)
    const slot = actor.slot
    if (weapon.shell) {
      if (actor.reserves[slot] > 0 && actor.mags[slot] < weapon.mag) {
        actor.mags[slot] += 1
        actor.reserves[slot] -= 1
      }
      if (actor.reserves[slot] > 0 && actor.mags[slot] < weapon.mag) actor.reloadLeft = weapon.reload
      return
    }
    const need = weapon.mag - actor.mags[slot]
    const taken = Math.min(need, actor.reserves[slot])
    actor.mags[slot] += taken
    actor.reserves[slot] -= taken
  }

  private fire(actor: Actor, weapon: WeaponDef): void {
    if (actor.mags[actor.slot] <= 0) {
      this.beginReload(actor)
      return
    }
    actor.mags[actor.slot] -= 1
    actor.nextFire = this.elapsed + 60 / weapon.rpm
    const origin = { x: actor.x, y: actor.y + eyeHeight(actor.crouch), z: actor.z }
    const base = lookDirection(actor.yaw, actor.pitch)
    this.events.push({ id: this.nextEvent++, kind: "shot", shooter: actor.id, weapon: weapon.id, x: origin.x, y: origin.y, z: origin.z, dx: base.x, dy: base.y, dz: base.z })
    const impacts: Impact[] = []
    let anyHead = false
    let victim = ""
    const grouped = new Map<string, { damage: number; head: boolean }>()
    for (let pellet = 0; pellet < weapon.pellets; pellet++) {
      const spread = this.spread(actor, weapon) * (Math.PI / 180)
      const dir = this.spreadDir(base, spread, actor.id, pellet)
      const hit = this.trace(actor, origin, dir, weapon.range)
      if (hit.kind === "world") {
        impacts.push({ x: hit.x, y: hit.y, z: hit.z, surface: hit.surface, nx: hit.nx, ny: hit.ny, nz: hit.nz })
      } else if (hit.kind === "actor") {
        const amount = this.damageAt(weapon, hit.distance, hit.head)
        const prev = grouped.get(hit.actor.id) ?? { damage: 0, head: false }
        prev.damage += amount
        prev.head = prev.head || hit.head
        grouped.set(hit.actor.id, prev)
        impacts.push({ x: hit.x, y: hit.y, z: hit.z, surface: "concrete", nx: 0, ny: 1, nz: 0 })
        anyHead = anyHead || hit.head
        victim = hit.actor.id
      }
    }
    this.events.push({ id: this.nextEvent++, kind: "impact", impacts, shooter: actor.id, weapon: weapon.id })
    for (const [id, info] of grouped) {
      this.hurt(actor, this.actors.get(id)!, info.damage, info.head)
    }
    if (victim) this.events.push({ id: this.nextEvent++, kind: "hit", shooter: actor.id, victim, head: anyHead, damage: grouped.get(victim)?.damage ?? 0 })
    actor.recoil += 1
  }

  private spread(actor: Actor, weapon: WeaponDef): number {
    if (!actor.grounded) return weapon.spreadAir
    if (actor.crouch > 0.5) return weapon.spreadCrouch
    if (Math.hypot(actor.vx, actor.vz) > 3.2) return weapon.spreadMove
    if (actor.aim > 0.65) return weapon.spreadAds
    return weapon.spreadStand
  }

  private spreadDir(base: Vec3, spread: number, id: string, pellet: number): Vec3 {
    if (spread <= 0) return base
    const hash = Math.sin((id.length + 1) * 12.3 + this.elapsed * 17 + pellet * 4.1) * 43758.5453
    const a = (hash - Math.floor(hash)) * Math.PI * 2
    const b = ((hash * 1.37) % 1) * spread
    const right = { x: Math.cos(actorYawSafe(base)), y: 0, z: -Math.sin(actorYawSafe(base)) }
    const up = { x: 0, y: 1, z: 0 }
    return normalize({
      x: base.x + right.x * Math.cos(a) * b + up.x * Math.sin(a) * b,
      y: base.y + Math.sin(a) * b,
      z: base.z + right.z * Math.cos(a) * b,
    })
  }

  private trace(shooter: Actor, origin: Vec3, dir: Vec3, range: number):
    | { kind: "none" }
    | { kind: "world"; x: number; y: number; z: number; surface: string; nx: number; ny: number; nz: number }
    | { kind: "actor"; actor: Actor; x: number; y: number; z: number; distance: number; head: boolean } {
    const world = rayWorld(origin, dir, this.map.colliders, range)
    let bestT = world ? world.t : range
    let best: Actor | null = null
    let head = false
    let point = { x: 0, y: 0, z: 0 }
    for (const other of this.actors.values()) {
      if (other.id === shooter.id || !other.alive || other.invuln > 0) continue
      if (usesTeams(this.ruleset) && other.team === shooter.team && other.team !== "F") continue
      const height = other.crouch > 0.5 ? 1.12 : 1.7
      const body = { minX: other.x - 0.36, maxX: other.x + 0.36, minY: other.y, maxY: other.y + height, minZ: other.z - 0.36, maxZ: other.z + 0.36, surface: "concrete" as const }
      const bodyHit = rayAABB(origin, dir, body, bestT)
      const headCenter = { x: other.x, y: other.y + height - 0.16, z: other.z }
      const headHit = raySphere(origin, dir, headCenter, 0.2, bestT)
      let chosen: { t: number; head: boolean } | null = null
      if (headHit != null && (!bodyHit || headHit < bodyHit.t)) chosen = { t: headHit, head: true }
      else if (bodyHit) {
        const hitY = origin.y + dir.y * bodyHit.t
        chosen = { t: bodyHit.t, head: hitY >= other.y + height * 0.78 }
      }
      if (!chosen) continue
      bestT = chosen.t
      best = other
      head = chosen.head
      point = { x: origin.x + dir.x * chosen.t, y: origin.y + dir.y * chosen.t, z: origin.z + dir.z * chosen.t }
    }
    if (best) return { kind: "actor", actor: best, ...point, distance: bestT, head }
    if (world) return { kind: "world", x: world.x, y: world.y, z: world.z, surface: world.surface, nx: world.nx, ny: world.ny, nz: world.nz }
    return { kind: "none" }
  }

  private damageAt(weapon: WeaponDef, distance: number, head: boolean): number {
    let scale = 1
    if (distance > weapon.falloffStart) {
      const span = Math.max(0.001, weapon.range - weapon.falloffStart)
      const t = Math.min(1, (distance - weapon.falloffStart) / span)
      scale = 1 - t * (1 - weapon.falloffMin)
    }
    return weapon.damage * scale * (head ? weapon.headMult : 1)
  }

  private hurt(attacker: Actor, victim: Actor, amount: number, _head: boolean): void {
    if (!victim.alive || victim.invuln > 0 || this.phase !== "live") return
    victim.hp = Math.max(0, victim.hp - amount)
    if (victim.hp > 0) return
    victim.alive = false
    victim.deaths += 1
    victim.respawn = 3
    if (attacker.id !== victim.id) attacker.kills += 1
    this.events.push({ id: this.nextEvent++, kind: "kill", shooter: attacker.id, victim: victim.id })
    if (this.scoreReached() || this.overtime) this.finish()
  }

  private respawn(actor: Actor): void {
    let best = spawnPoint(this.map, actor.team, actor.deaths + actor.kills)
    let bestD = -1
    const pools = actor.team === "B" ? this.map.spawns.B : this.map.spawns.A
    for (const spot of pools) {
      let near = 999
      for (const other of this.actors.values()) {
        if (!other.alive || other.id === actor.id) continue
        near = Math.min(near, Math.hypot(other.x - spot.x, other.z - spot.z))
      }
      if (near > bestD) {
        bestD = near
        best = spot
      }
    }
    actor.x = best.x
    actor.y = best.y
    actor.z = best.z
    actor.vx = 0
    actor.vy = 0
    actor.vz = 0
    actor.hp = PLAYER_HP
    actor.alive = true
    actor.invuln = 1.4
    const weapon = this.weaponOf(actor)
    actor.mags[actor.slot] = weapon.mag
    actor.reserves[actor.slot] = weapon.reserve
    actor.reloadLeft = 0
  }

  private scoreReached(): boolean {
    if (usesTeams(this.ruleset)) {
      return this.teamKills("A") >= this.scoreLimit || this.teamKills("B") >= this.scoreLimit
    }
    for (const actor of this.actors.values()) if (actor.kills >= this.scoreLimit) return true
    return false
  }

  teamKills(team: Team): number {
    let total = 0
    for (const actor of this.actors.values()) if (actor.team === team) total += actor.kills
    return total
  }

  private onTime(): void {
    const leader = this.leader()
    if (leader === "draw") {
      this.overtime = true
      this.time = 0
      return
    }
    this.finish()
  }

  leader(): Team | string | "draw" {
    if (usesTeams(this.ruleset)) {
      const a = this.teamKills("A")
      const b = this.teamKills("B")
      if (a === b) return "draw"
      return a > b ? "A" : "B"
    }
    let best = -1
    let id = ""
    let tie = false
    for (const actor of this.actors.values()) {
      if (actor.kills > best) {
        best = actor.kills
        id = actor.id
        tie = false
      } else if (actor.kills === best) tie = true
    }
    if (best < 0 || tie) return "draw"
    return id
  }

  forceEnd(): void {
    this.finish()
  }

  private finish(): void {
    if (this.phase === "end") return
    this.phase = "end"
    this.winner = this.leader()
  }

  consumeEvents(): GameEvent[] {
    const events = this.events
    this.events = []
    return events
  }

  snapshot(): { phase: string; time: number; overtime: boolean; countdown: number; winner: string; actors: PublicActor[] } {
    return {
      phase: this.phase,
      time: this.time,
      overtime: this.overtime,
      countdown: this.countdown,
      winner: String(this.winner),
      actors: [...this.actors.values()].map((actor) => ({
        id: actor.id,
        name: actor.name,
        team: actor.team,
        x: round(actor.x), y: round(actor.y), z: round(actor.z),
        yaw: round(actor.yaw), pitch: round(actor.pitch),
        crouch: round(actor.crouch), vx: round(actor.vx), vz: round(actor.vz),
        hp: Math.round(actor.hp), alive: actor.alive, kills: actor.kills, deaths: actor.deaths,
        weapon: this.weaponOf(actor).id, mag: actor.mags[actor.slot], reserve: actor.reserves[actor.slot],
        aim: round(actor.aim), ready: actor.ready, host: actor.host, skin: actor.skin,
        reload: actor.reloadLeft > 0,
      })),
    }
  }
}

function round(value: number): number {
  return Math.round(value * 1000) / 1000
}

function normalize(v: Vec3): Vec3 {
  const length = Math.hypot(v.x, v.y, v.z) || 1
  return { x: v.x / length, y: v.y / length, z: v.z / length }
}

function actorYawSafe(dir: Vec3): number {
  return Math.atan2(-dir.x, dir.z)
}

function raySphere(origin: Vec3, dir: Vec3, center: Vec3, radius: number, maxT: number): number | null {
  const ox = origin.x - center.x
  const oy = origin.y - center.y
  const oz = origin.z - center.z
  const b = ox * dir.x + oy * dir.y + oz * dir.z
  const c = ox * ox + oy * oy + oz * oz - radius * radius
  const disc = b * b - c
  if (disc < 0) return null
  const t = -b - Math.sqrt(disc)
  if (t < 0 || t > maxT) return null
  return t
}

export function blankInput(): InputState {
  return emptyInput()
}
