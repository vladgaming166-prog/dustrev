import { MODEL_BOUNDS } from "./bounds.ts"
import type { Surface } from "./content.ts"

export type Vec3 = { x: number; y: number; z: number }

export type Piece = {
  model: string
  x: number
  y: number
  z: number
  yaw: number
  scale: number
  solid: boolean
  surface: Surface
}

export type Collider = {
  minX: number
  minY: number
  minZ: number
  maxX: number
  maxY: number
  maxZ: number
  surface: Surface
}

export type MapData = {
  id: "dust" | "neon"
  name: string
  pieces: Piece[]
  colliders: Collider[]
  spawns: { A: Vec3[]; B: Vec3[] }
  minX: number
  maxX: number
  minZ: number
  maxZ: number
}

export function modelUrl(model: string): string {
  if (model.startsWith("ph:")) {
    const name = model.slice(3)
    return `/assets/models/ph/${name}/${name}_1k.gltf`
  }
  if (model.startsWith("weapon:")) return `/assets/models/weapons/${model.slice(7)}.glb`
  return `/assets/models/factory/${model}.glb`
}

export function rotateY(x: number, z: number, yaw: number): { x: number; z: number } {
  const c = Math.cos(yaw)
  const s = Math.sin(yaw)
  return { x: x * c - z * s, z: x * s + z * c }
}

export function lookDirection(yaw: number, pitch: number): Vec3 {
  const cp = Math.cos(pitch)
  return { x: -Math.sin(yaw) * cp, y: -Math.sin(pitch), z: Math.cos(yaw) * cp }
}

export function wishWorld(wishX: number, wishZ: number, yaw: number): { x: number; z: number } {
  const forward = rotateY(0, 1, yaw)
  const right = rotateY(1, 0, yaw)
  return { x: right.x * wishX + forward.x * wishZ, z: right.z * wishX + forward.z * wishZ }
}

function pieceCollider(piece: Piece): Collider | null {
  if (!piece.solid) return null
  const bounds = MODEL_BOUNDS[piece.model]
  if (!bounds) return null
  const scale = piece.scale
  let minX = Infinity
  let minY = Infinity
  let minZ = Infinity
  let maxX = -Infinity
  let maxY = -Infinity
  let maxZ = -Infinity
  const xs = [bounds.min[0] * scale, bounds.max[0] * scale]
  const ys = [bounds.min[1] * scale, bounds.max[1] * scale]
  const zs = [bounds.min[2] * scale, bounds.max[2] * scale]
  for (const lx of xs) {
    for (const ly of ys) {
      for (const lz of zs) {
        const flat = rotateY(lx, lz, piece.yaw)
        const x = piece.x + flat.x
        const y = piece.y + ly
        const z = piece.z + flat.z
        minX = Math.min(minX, x)
        minY = Math.min(minY, y)
        minZ = Math.min(minZ, z)
        maxX = Math.max(maxX, x)
        maxY = Math.max(maxY, y)
        maxZ = Math.max(maxZ, z)
      }
    }
  }
  return { minX, minY, minZ, maxX, maxY, maxZ, surface: piece.surface }
}

export function collidersFromPieces(pieces: Piece[], extra: Collider[] = []): Collider[] {
  const list = extra.slice()
  for (const piece of pieces) {
    const collider = pieceCollider(piece)
    if (collider) list.push(collider)
  }
  return list
}

export function overlap(a: Collider, b: Collider): boolean {
  return a.minX < b.maxX && a.maxX > b.minX && a.minY < b.maxY && a.maxY > b.minY && a.minZ < b.maxZ && a.maxZ > b.minZ
}

export type Body = { x: number; y: number; z: number; crouch: number; vx: number; vy: number; vz: number; grounded: boolean }

const RADIUS = 0.34
const STAND = 1.7
const CROUCH = 1.12

export function bodyHeight(crouch: number): number {
  return crouch > 0.5 ? CROUCH : STAND
}

export function eyeHeight(crouch: number): number {
  return crouch > 0.5 ? 1.02 : 1.58
}

function bodyBox(body: Body): Collider {
  const height = bodyHeight(body.crouch)
  return {
    minX: body.x - RADIUS, maxX: body.x + RADIUS,
    minY: body.y, maxY: body.y + height,
    minZ: body.z - RADIUS, maxZ: body.z + RADIUS,
    surface: "concrete",
  }
}

function blocked(body: Body, colliders: Collider[]): Collider | null {
  const box = bodyBox(body)
  for (const collider of colliders) {
    if (overlap(box, collider)) return collider
  }
  return null
}

export function moveBody(body: Body, wishX: number, wishZ: number, yaw: number, sprint: boolean, jump: boolean, crouch: boolean, dt: number, colliders: Collider[]): void {
  const target = crouch ? 1 : 0
  body.crouch += (target - body.crouch) * Math.min(1, dt * 10)
  const speed = body.crouch > 0.5 ? 2.9 : sprint && body.grounded ? 8.15 : 5.6
  const wish = wishWorld(wishX, wishZ, yaw)
  const length = Math.hypot(wish.x, wish.z)
  const dirX = length > 0 ? wish.x / length : 0
  const dirZ = length > 0 ? wish.z / length : 0
  const accel = (body.grounded ? 48 : 14) * dt
  if (body.grounded) {
    body.vx *= Math.max(0, 1 - 8 * dt)
    body.vz *= Math.max(0, 1 - 8 * dt)
  }
  body.vx += (dirX * speed - body.vx) * Math.min(1, accel)
  body.vz += (dirZ * speed - body.vz) * Math.min(1, accel)
  if (jump && body.grounded && body.crouch < 0.4) {
    body.vy = 7.5
    body.grounded = false
  }
  body.vy -= 24 * dt
  stepAxis(body, "x", body.vx * dt, colliders)
  stepAxis(body, "z", body.vz * dt, colliders)
  const before = body.y
  body.y += body.vy * dt
  const hit = blocked(body, colliders)
  if (hit) {
    if (body.vy <= 0) {
      body.y = hit.maxY
      body.grounded = true
    } else {
      body.y = before
    }
    body.vy = 0
  } else if (body.y > 0.04) {
    body.grounded = false
  }
  if (body.y < 0) {
    body.y = 0
    body.vy = 0
    body.grounded = true
  }
}

function stepAxis(body: Body, axis: "x" | "z", delta: number, colliders: Collider[]): void {
  if (delta === 0) return
  body[axis] += delta
  const hit = blocked(body, colliders)
  if (!hit) return
  const raised = body.y
  body.y += 0.48
  if (!blocked(body, colliders)) return
  body.y = raised
  body[axis] -= delta
  if (axis === "x") body.vx = 0
  else body.vz = 0
}

export type RayHit = { t: number; x: number; y: number; z: number; surface: Surface; nx: number; ny: number; nz: number }

export function rayAABB(origin: Vec3, dir: Vec3, box: Collider, maxT: number): RayHit | null {
  let tMin = 0
  let tMax = maxT
  let nx = 0
  let ny = 0
  let nz = 0
  const slabs: Array<["x" | "y" | "z", number, number]> = [
    ["x", box.minX, box.maxX],
    ["y", box.minY, box.maxY],
    ["z", box.minZ, box.maxZ],
  ]
  for (const [axis, min, max] of slabs) {
    const o = origin[axis]
    const d = dir[axis]
    if (Math.abs(d) < 1e-8) {
      if (o < min || o > max) return null
      continue
    }
    let t1 = (min - o) / d
    let t2 = (max - o) / d
    let enterN = -1
    if (t1 > t2) {
      const swap = t1
      t1 = t2
      t2 = swap
      enterN = 1
    }
    if (t1 > tMin) {
      tMin = t1
      nx = 0
      ny = 0
      nz = 0
      if (axis === "x") nx = enterN
      if (axis === "y") ny = enterN
      if (axis === "z") nz = enterN
    }
    tMax = Math.min(tMax, t2)
    if (tMin > tMax) return null
  }
  if (tMin < 0 || tMin > maxT) return null
  return {
    t: tMin,
    x: origin.x + dir.x * tMin,
    y: origin.y + dir.y * tMin,
    z: origin.z + dir.z * tMin,
    surface: box.surface,
    nx, ny, nz,
  }
}

export function rayWorld(origin: Vec3, dir: Vec3, colliders: Collider[], maxT: number): RayHit | null {
  let best: RayHit | null = null
  for (const collider of colliders) {
    const hit = rayAABB(origin, dir, collider, maxT)
    if (hit && (!best || hit.t < best.t)) best = hit
  }
  return best
}

export type Grid = { step: number; minX: number; minZ: number; cols: number; rows: number; blocked: Uint8Array }

export function makeGrid(map: MapData, step = 2): Grid {
  const minX = map.minX
  const minZ = map.minZ
  const cols = Math.ceil((map.maxX - map.minX) / step)
  const rows = Math.ceil((map.maxZ - map.minZ) / step)
  const blocked = new Uint8Array(cols * rows)
  for (let iz = 0; iz < rows; iz++) {
    for (let ix = 0; ix < cols; ix++) {
      const x = minX + (ix + 0.5) * step
      const z = minZ + (iz + 0.5) * step
      const probe: Collider = {
        minX: x - 0.3, maxX: x + 0.3, minY: 0.25, maxY: 1.4, minZ: z - 0.3, maxZ: z + 0.3, surface: "concrete",
      }
      for (const collider of map.colliders) {
        if (collider.maxY < 0.4) continue
        if (overlap(probe, collider)) {
          blocked[iz * cols + ix] = 1
          break
        }
      }
    }
  }
  return { step, minX, minZ, cols, rows, blocked }
}

function cellIndex(grid: Grid, x: number, z: number): { ix: number; iz: number } | null {
  const ix = Math.floor((x - grid.minX) / grid.step)
  const iz = Math.floor((z - grid.minZ) / grid.step)
  if (ix < 0 || iz < 0 || ix >= grid.cols || iz >= grid.rows) return null
  return { ix, iz }
}

export function route(grid: Grid, from: Vec3, to: Vec3): Vec3[] {
  const start = cellIndex(grid, from.x, from.z)
  const goal = cellIndex(grid, to.x, to.z)
  if (!start || !goal) return [to]
  const key = (ix: number, iz: number) => iz * grid.cols + ix
  if (grid.blocked[key(goal.ix, goal.iz)]) return [to]
  const open: Array<{ ix: number; iz: number; f: number }> = [{ ix: start.ix, iz: start.iz, f: 0 }]
  const came = new Map<number, number>()
  const cost = new Map<number, number>([[key(start.ix, start.iz), 0]])
  const seen = new Set<number>()
  while (open.length) {
    open.sort((a, b) => a.f - b.f)
    const current = open.shift()!
    const id = key(current.ix, current.iz)
    if (seen.has(id)) continue
    seen.add(id)
    if (current.ix === goal.ix && current.iz === goal.iz) {
      const path: Vec3[] = []
      let cursor = id
      while (came.has(cursor)) {
        const ix = cursor % grid.cols
        const iz = Math.floor(cursor / grid.cols)
        path.push({ x: grid.minX + (ix + 0.5) * grid.step, y: 0, z: grid.minZ + (iz + 0.5) * grid.step })
        cursor = came.get(cursor)!
      }
      path.reverse()
      path.push(to)
      return path
    }
    for (const [dx, dz] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const ix = current.ix + dx
      const iz = current.iz + dz
      if (ix < 0 || iz < 0 || ix >= grid.cols || iz >= grid.rows) continue
      const next = key(ix, iz)
      if (grid.blocked[next]) continue
      const nextCost = (cost.get(id) ?? 0) + 1
      if (nextCost >= (cost.get(next) ?? 1e9)) continue
      cost.set(next, nextCost)
      came.set(next, id)
      open.push({ ix, iz, f: nextCost + Math.abs(ix - goal.ix) + Math.abs(iz - goal.iz) })
    }
  }
  return [to]
}

export function lineBlocked(map: MapData, from: Vec3, to: Vec3): boolean {
  const dx = to.x - from.x
  const dy = to.y - from.y
  const dz = to.z - from.z
  const length = Math.hypot(dx, dy, dz) || 1
  const dir = { x: dx / length, y: dy / length, z: dz / length }
  const hit = rayWorld(from, dir, map.colliders, length - 0.2)
  return hit != null
}
