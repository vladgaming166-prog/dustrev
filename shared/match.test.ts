import assert from "node:assert/strict"
import test from "node:test"
import { maximumPlayers, minimumPlayers, assignTeam } from "./content.ts"
import { getMap } from "./maps.ts"
import { blankInput, MatchSim } from "./match.ts"
import { moveBody, type Body } from "./world.ts"

test("mode sizes and 2v1 teams", () => {
  assert.equal(minimumPlayers("duel"), 2)
  assert.equal(maximumPlayers("duo"), 4)
  assert.equal(maximumPlayers("stack"), 3)
  assert.equal(maximumPlayers("ffa"), 8)
  assert.equal(assignTeam("stack", { A: 0, B: 0, F: 0 }), "A")
  assert.equal(assignTeam("stack", { A: 2, B: 0, F: 0 }), "B")
  assert.equal(assignTeam("ffa", { A: 0, B: 0, F: 0 }), "F")
})

test("movement stops on a wall", () => {
  const map = getMap("dust")
  const body: Body = { x: -12, y: 0, z: -14, vx: 0, vy: 0, vz: 0, crouch: 0, grounded: true }
  for (let i = 0; i < 40; i++) moveBody(body, 0, -1, 0, true, false, false, 0.05, map.colliders)
  assert.ok(body.z < -15, `did not move south ${body.z}`)
  assert.ok(body.z > -18.2, `walked through the south wall ${body.z}`)
})

test("sniper headshot eliminates and body shot does not", () => {
  const sim = new MatchSim("dust", "duel")
  sim.phase = "live"
  const player = sim.addActor("p", "DUST", "sniper_longbow", "pistol_viper", "night_ops")
  const bot = sim.addActor("b", "REVENANT", "ar_mk2", "pistol_viper", "carbon")
  player.x = 0
  player.y = 0
  player.z = -12
  player.invuln = 0
  bot.x = 0
  bot.y = 0
  bot.z = -4
  bot.invuln = 0
  const bodyShot = { ...blankInput(), yaw: 0, pitch: Math.atan2(1.2, 8), shoot: true }
  sim.setInput("p", bodyShot)
  sim.step(0.05)
  assert.ok(bot.hp < 100, `body shot missed, hp ${bot.hp}`)
  assert.equal(bot.alive, true)
  bot.hp = 100
  const head = { ...bodyShot, pitch: Math.atan2(1.58 - 1.52, 8) }
  sim.setInput("p", { ...head, shoot: false })
  sim.step(0.05)
  player.nextFire = 0
  sim.setInput("p", head)
  sim.step(0.05)
  assert.equal(bot.alive, false)
  assert.equal(player.kills, 1)
})

test("teammates do not damage each other", () => {
  const sim = new MatchSim("dust", "duo")
  sim.phase = "live"
  const a = sim.addActor("a", "A", "ar_mk2", "pistol_viper", "night_ops")
  const b = sim.addActor("b", "B", "ar_mk2", "pistol_viper", "ghost_white")
  b.team = "A"
  a.invuln = 0
  b.invuln = 0
  a.x = 0
  a.z = 0
  b.x = 0
  b.z = 4
  sim.setInput("a", { ...blankInput(), shoot: true })
  sim.step(0.05)
  assert.equal(b.hp, 100)
})

test("first to ten ends the match", () => {
  const sim = new MatchSim("dust", "duel")
  sim.phase = "live"
  const player = sim.addActor("p", "DUST", "ar_mk2", "pistol_viper", "night_ops")
  sim.addActor("b", "REVENANT", "ar_mk2", "pistol_viper", "warden")
  player.kills = 10
  sim.step(0.05)
  assert.equal(sim.phase, "end")
})
