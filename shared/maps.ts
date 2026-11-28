import type { Surface } from "./content.ts"
import { collidersFromPieces, type Collider, type MapData, type Piece, type Vec3 } from "./world.ts"

function piece(model: string, x: number, y: number, z: number, yaw = 0, scale = 1, solid = true, surface: Surface = "metal"): Piece {
  return { model, x, y, z, yaw, scale, solid, surface }
}

function wallRun(pieces: Piece[], x0: number, z0: number, x1: number, z1: number, model = "structure-wall", surface: Surface = "concrete"): void {
  const dx = x1 - x0
  const dz = z1 - z0
  const length = Math.hypot(dx, dz)
  if (length < 0.1) return
  const yaw = Math.atan2(-dx / length, dz / length)
  const step = 1
  const count = Math.max(1, Math.round(length / step))
  for (let i = 0; i < count; i++) {
    const t = (i + 0.5) / count
    pieces.push(piece(model, x0 + dx * t, 0, z0 + dz * t, yaw, 1, true, surface))
  }
}

function dust(): MapData {
  const pieces: Piece[] = []
  wallRun(pieces, -24, -18, 24, -18)
  wallRun(pieces, -24, 18, 24, 18)
  wallRun(pieces, -24, -18, -24, 18)
  wallRun(pieces, 24, -18, 24, 18)
  for (const x of [-16, -8, 8, 16]) {
    pieces.push(piece("structure-window", x, 0, -18, -Math.PI / 2, 1, true, "concrete"))
    pieces.push(piece("structure-window", x, 0, 18, -Math.PI / 2, 1, true, "concrete"))
  }
  const cover: Array<[string, number, number, number, number, Surface]> = [
    ["machine", -8, 0, -6, 0.4, "metal"],
    ["machine-fortified", 6, 0, 5, -0.6, "metal"],
    ["machine-window", -2, 0, 8, 1.2, "metal"],
    ["machine", 10, 0, -8, 0.2, "metal"],
    ["box-large", -4, 0, -2, 0.3, "metal"],
    ["box-large", -3.2, 0.55, -2.1, 0.8, "metal"],
    ["box-wide", 2, 0, -4, 0.5, "metal"],
    ["box-small", 2.4, 0.5, -3.6, 0.2, "metal"],
    ["ph:old_military_crate", -12, 0, 4, 0.4, "metal"],
    ["ph:wooden_military_crate", 12, 0, 2, -0.3, "dirt"],
    ["ph:barrel_03", -6, 0, 6, 0, "metal"],
    ["ph:barrel_03", -5.4, 0, 6.6, 0.4, "metal"],
    ["ph:propane_tank", 7, 0, -2, 0.2, "metal"],
    ["ph:industrial_pastic_container", 0, 0, -8, 0.6, "dirt"],
    ["ph:plastic_crate_02", -1, 0, 2, 0.2, "dirt"],
    ["ph:plastic_crate_02", -0.6, 0.25, 2.2, 1, "dirt"],
    ["ph:concrete_road_barrier_02", -14, 0, -4, 0.15, "concrete"],
    ["ph:concrete_road_barrier_02", 14, 0, 7, 2.8, "concrete"],
    ["conveyor-long", 0, 0, 0, 0.2, "metal"],
    ["conveyor-bars", 4, 0, 1, 1.4, "metal"],
    ["catwalk-straight", -10, 0, 0, 1.57, "metal"],
    ["catwalk-straight", 9, 0, -1, 0.4, "metal"],
    ["pipe-large-long", -20, 1.2, 0, 0, "metal"],
    ["pipe-large-long", -20, 1.8, 0, 0, "metal"],
    ["pipe-large-bend", -20, 1.5, 8, 0.5, "metal"],
    ["pipe-large-curve", 18, 1.3, -6, 1, "metal"],
    ["crane", 0, 0, 12, 0.2, "metal"],
    ["screen-panel-wide", -18, 1.4, 10, 1.57, "metal"],
    ["door-wide-closed", 18, 0, 10, 0.4, "metal"],
    ["structure-high", -6, 0, -10, 0, "concrete"],
    ["structure-medium", 5, 0, 10, 0.8, "concrete"],
    ["structure-short", 8, 0, -12, 0.2, "concrete"],
  ]
  for (const [model, x, y, z, yaw, surface] of cover) pieces.push(piece(model, x, y, z, yaw, 1, true, surface))
  for (let i = 0; i < 6; i++) pieces.push(piece("pipe-large", 20, 0.4 + i * 0.35, -12 + i * 1.5, i * 0.4, 1, true, "metal"))
  const ground: Collider = { minX: -30, maxX: 30, minY: -2, maxY: 0, minZ: -24, maxZ: 24, surface: "concrete" }
  return {
    id: "dust",
    name: "Dust Arena",
    pieces,
    colliders: collidersFromPieces(pieces, [ground]),
    spawns: {
      A: [{ x: -18, y: 0, z: -14 }, { x: -18, y: 0, z: 14 }],
      B: [{ x: 18, y: 0, z: 14 }, { x: 18, y: 0, z: -14 }],
    },
    minX: -23, maxX: 23, minZ: -17, maxZ: 17,
  }
}

function neon(): MapData {
  const pieces: Piece[] = []
  wallRun(pieces, -20, -20, 20, -20, "structure-wall", "metal")
  wallRun(pieces, -20, 20, 20, 20, "structure-wall", "metal")
  wallRun(pieces, -20, -20, -20, 20, "structure-wall", "metal")
  wallRun(pieces, 20, -20, 20, 20, "structure-wall", "metal")
  for (const x of [-12, 0, 12]) {
    pieces.push(piece("structure-window-wide", x, 0, -20, -Math.PI / 2, 1, true, "glass"))
    pieces.push(piece("structure-window-wide", x, 0, 20, -Math.PI / 2, 1, true, "glass"))
  }
  const rows: Array<[string, number, number, number, Surface]> = [
    ["pipe-glass-large-long", -8, 2.2, 0, "glass"],
    ["pipe-glass-large-long", 8, 2.4, 0, "glass"],
    ["pipe-glass-large", 0, 2.6, -8, "glass"],
    ["pipe-glass-large-bend", 8, 2.2, 8, "glass"],
    ["screen-panel-flat", -16, 1.5, 0, "metal"],
    ["screen-panel-wide", 16, 1.6, 4, "metal"],
    ["screen-panel-wide", 0, 1.5, 14, "metal"],
    ["machine", -6, 0, -8, "metal"],
    ["machine-window", 6, 0, 8, "metal"],
    ["catwalk-straight", 0, 0, 0, "metal"],
    ["catwalk-corner", -4, 0, 4, "metal"],
    ["catwalk-stairs", 10, 0, -6, "metal"],
    ["ph:modular_industrial_pipes_01", -14, 1, 8, "metal"],
    ["ph:modular_industrial_pipes_01", 14, 1, -10, "metal"],
    ["ph:concrete_road_barrier_02", -4, 0, 10, "concrete"],
    ["ph:barrel_03", 4, 0, -12, "metal"],
    ["ph:plastic_crate_02", 2, 0, 6, "dirt"],
    ["structure-doorway", -10, 0, 6, "metal"],
    ["structure-doorway-wide", 10, 0, -2, "metal"],
    ["structure-corner-outer", -16, 0, -16, "metal"],
    ["structure-corner-inner", 16, 0, 16, "metal"],
  ]
  for (const [model, x, z, yaw, surface] of rows) pieces.push(piece(model, x, model.includes("pipe") || model.startsWith("ph:modular") || model.startsWith("screen") ? 1.2 : 0, z, yaw, 1, true, surface))
  const ground: Collider = { minX: -26, maxX: 26, minY: -2, maxY: 0, minZ: -26, maxZ: 26, surface: "metal" }
  return {
    id: "neon",
    name: "Neon Facility",
    pieces,
    colliders: collidersFromPieces(pieces, [ground]),
    spawns: {
      A: [{ x: -15, y: 0, z: -12 }, { x: -12, y: 0, z: 14 }],
      B: [{ x: 15, y: 0, z: 12 }, { x: 12, y: 0, z: -14 }],
    },
    minX: -18, maxX: 18, minZ: -18, maxZ: 18,
  }
}

const MAPS: Record<string, MapData> = { dust: dust(), neon: neon() }

export function getMap(id: string): MapData {
  return MAPS[id] ?? MAPS.dust
}

export function spawnPoint(map: MapData, team: "A" | "B" | "F", salt: number): Vec3 {
  const pool = team === "B" ? map.spawns.B : map.spawns.A
  return pool[Math.abs(salt) % pool.length]
}
