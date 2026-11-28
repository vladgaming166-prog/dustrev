import { weaponById } from "./content.ts"
import type { MatchSim } from "./match.ts"
import { blankInput, type InputState } from "./match.ts"
import { lineBlocked, route, type Grid, type Vec3 } from "./world.ts"

export type Difficulty = "easy" | "normal" | "hard" | "insane"

const TUNING: Record<Difficulty, { reaction: number; spread: number; strafe: number; fire: number }> = {
  easy: { reaction: 0.72, spread: 2.4, strafe: 1.4, fire: 0.55 },
  normal: { reaction: 0.38, spread: 1.15, strafe: 2.4, fire: 0.85 },
  hard: { reaction: 0.2, spread: 0.45, strafe: 3.4, fire: 1 },
  insane: { reaction: 0.08, spread: 0.12, strafe: 4.2, fire: 1 },
}

type Brain = { reaction: number; strafe: number; path: Vec3[]; cool: number }

export class BotBrain {
  brains = new Map<string, Brain>()

  constructor(private difficulty: Difficulty) {}

  think(sim: MatchSim, botId: string, grid: Grid, dt: number): InputState {
    const bot = sim.actors.get(botId)
    const input = blankInput()
    if (!bot || !bot.alive || sim.phase !== "live") return input
    let brain = this.brains.get(botId)
    if (!brain) {
      brain = { reaction: 0, strafe: 1, path: [], cool: 0 }
      this.brains.set(botId, brain)
    }
    const tune = TUNING[this.difficulty]
    const foe = nearestEnemy(sim, botId)
    if (!foe) return input
    const eye = { x: bot.x, y: bot.y + (bot.crouch > 0.5 ? 1 : 1.58), z: bot.z }
    const aim = { x: foe.x, y: foe.y + 1.15, z: foe.z }
    const see = !lineBlocked(sim.map, eye, aim)
    const dx = aim.x - eye.x
    const dy = aim.y - eye.y
    const dz = aim.z - eye.z
    input.yaw = Math.atan2(-dx, dz)
    input.pitch = Math.atan2(-dy, Math.hypot(dx, dz))
    const weapon = weaponById(bot.slot === 0 ? bot.primary : bot.secondary)
    if (bot.mags[bot.slot] <= 0) input.reload = true
    if (see) {
      brain.reaction += dt
      brain.cool -= dt
      const dist = Math.hypot(dx, dz)
      if (brain.reaction >= tune.reaction && brain.cool <= 0 && dist < weapon.range) {
        input.shoot = true
        input.aim = dist > 12
        brain.cool = weapon.automatic ? 0 : 60 / weapon.rpm / Math.max(0.35, tune.fire)
      }
      input.wishX = brain.strafe
      if (dist < 4) input.wishZ = -0.6
      else if (dist > 18) input.wishZ = 0.8
      else input.wishZ = 0.15
      if (Math.sin(sim.elapsed * 1.7) > 0.92) brain.strafe *= -1
      if (bot.hp < 45 && this.difficulty !== "easy") input.crouch = true
    } else {
      brain.reaction = 0
      if (brain.path.length === 0 || sim.elapsed % 0.6 < dt) {
        const goal = this.difficulty === "insane" || this.difficulty === "hard" ? flank(bot, foe) : { x: foe.x, y: 0, z: foe.z }
        brain.path = route(grid, bot, goal)
      }
      const next = brain.path[0]
      if (next) {
        const mx = next.x - bot.x
        const mz = next.z - bot.z
        if (Math.hypot(mx, mz) < 1.2) brain.path.shift()
        input.yaw = Math.atan2(-mx, mz)
        input.wishZ = 1
        input.sprint = this.difficulty !== "easy"
      }
    }
    if (tune.spread > 0.2) input.yaw += Math.sin(sim.elapsed * 9 + bot.x) * tune.spread * 0.01
    return input
  }
}

function nearestEnemy(sim: MatchSim, id: string) {
  const self = sim.actors.get(id)
  if (!self) return undefined
  let best: { x: number; y: number; z: number } | undefined
  let dist = 1e9
  for (const other of sim.actors.values()) {
    if (other.id === id || !other.alive) continue
    if (other.team === self.team && other.team !== "F") continue
    const d = Math.hypot(other.x - self.x, other.z - self.z)
    if (d < dist) {
      dist = d
      best = other
    }
  }
  return best
}

function flank(bot: { x: number; z: number }, foe: { x: number; z: number }): Vec3 {
  const dx = foe.x - bot.x
  const dz = foe.z - bot.z
  return { x: foe.x + -dz * 0.35, y: 0, z: foe.z + dx * 0.35 }
}
