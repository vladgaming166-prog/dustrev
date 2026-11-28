import { createHmac, randomBytes, scryptSync, timingSafeEqual } from "node:crypto"
import { createServer, type IncomingMessage, type ServerResponse } from "node:http"
import { mkdirSync } from "node:fs"
import { dirname } from "node:path"
import { DatabaseSync } from "node:sqlite"
import { WebSocketServer, type WebSocket } from "ws"
import { maximumPlayers, minimumPlayers, normalizeRuleset, type WeaponId } from "../../shared/content.ts"
import { blankInput, MatchSim, type InputState } from "../../shared/match.ts"

const PORT = Number(process.env.PORT || 8787)
const ORIGIN = process.env.CLIENT_ORIGIN || "*"
const SECRET = process.env.JWT_SECRET || "dustrev-dev-secret-change-me"
const DB_PATH = process.env.DATABASE_PATH || "data/dustrev.sqlite"
const TTL = 12_000
const WEAPON_IDS = new Set(["ar_mk2", "sniper_longbow", "pistol_viper", "smg_ripple", "shotgun_breach"])
const SKIN_IDS = new Set(["night_ops", "ghost_white", "carbon", "neon_edge", "warden"])

mkdirSync(dirname(DB_PATH), { recursive: true })
const db = new DatabaseSync(DB_PATH)
db.exec(`
  create table if not exists users (
    id text primary key,
    email text unique,
    username text unique,
    password text not null,
    created integer not null
  );
  create table if not exists profiles (
    user_id text primary key,
    skin text not null,
    primary_weapon text not null,
    secondary_weapon text not null,
    xp integer not null,
    matches integer not null,
    wins integer not null,
    losses integer not null,
    kills integer not null,
    deaths integer not null,
    playtime integer not null
  );
  create table if not exists servers (
    id text primary key,
    name text not null,
    mode text not null,
    map text not null,
    visibility text not null,
    code text not null,
    host text not null,
    players integer not null,
    max_players integer not null,
    last_seen integer not null
  );
`)
db.exec("delete from servers")

type Profile = {
  skin: string
  primary: string
  secondary: string
  xp: number
  matches: number
  wins: number
  losses: number
  kills: number
  deaths: number
  playtime: number
}

type Member = {
  socket: WebSocket
  userId: string
  name: string
  skin: string
  primary: string
  secondary: string
  ready: boolean
  input: InputState
  goneAt: number
}

type Room = {
  id: string
  name: string
  code: string
  visibility: "public" | "private"
  ruleset: string
  map: string
  max: number
  hostId: string
  members: Map<string, Member>
  sim: MatchSim | null
  started: boolean
  closed: boolean
}

const rooms = new Map<string, Room>()

function send(socket: WebSocket, payload: unknown): void {
  if (socket.readyState === 1) socket.send(JSON.stringify(payload))
}

function hashPassword(password: string): string {
  const salt = randomBytes(16).toString("hex")
  const hash = scryptSync(password, salt, 32).toString("hex")
  return `${salt}:${hash}`
}

function checkPassword(password: string, stored: string): boolean {
  const [salt, hash] = stored.split(":")
  if (!salt || !hash) return false
  const next = scryptSync(password, salt, 32)
  const prev = Buffer.from(hash, "hex")
  if (next.length !== prev.length) return false
  return timingSafeEqual(next, prev)
}

function sign(user: { id: string; username: string }): string {
  const body = Buffer.from(JSON.stringify({ ...user, exp: Date.now() + 14 * 864e5 })).toString("base64url")
  const sig = createHmac("sha256", SECRET).update(body).digest("base64url")
  return `${body}.${sig}`
}

function verify(token: string): { id: string; username: string } | null {
  const [body, sig] = token.split(".")
  if (!body || !sig) return null
  const expected = createHmac("sha256", SECRET).update(body).digest("base64url")
  const a = Buffer.from(sig)
  const b = Buffer.from(expected)
  if (a.length !== b.length || !timingSafeEqual(a, b)) return null
  const payload = JSON.parse(Buffer.from(body, "base64url").toString()) as { id: string; username: string; exp: number }
  if (!payload.exp || payload.exp < Date.now()) return null
  return { id: payload.id, username: payload.username }
}

function readBody(req: IncomingMessage): Promise<Record<string, unknown>> {
  return new Promise((resolve, reject) => {
    const chunks: Buffer[] = []
    req.on("data", (chunk) => chunks.push(Buffer.from(chunk)))
    req.on("end", () => {
      if (!chunks.length) return resolve({})
      try {
        const parsed = JSON.parse(Buffer.concat(chunks).toString())
        resolve(parsed && typeof parsed === "object" ? parsed : {})
      } catch (error) {
        reject(error)
      }
    })
  })
}

function json(res: ServerResponse, code: number, payload: unknown): void {
  const body = JSON.stringify(payload)
  res.writeHead(code, {
    "content-type": "application/json",
    "content-length": Buffer.byteLength(body),
    "access-control-allow-origin": ORIGIN === "*" ? "*" : ORIGIN,
    "access-control-allow-headers": "content-type, authorization",
    "access-control-allow-methods": "GET,POST,PUT,DELETE,OPTIONS",
  })
  res.end(body)
}

function userFrom(req: IncomingMessage): { id: string; username: string } | null {
  const header = req.headers.authorization || ""
  const token = header.startsWith("Bearer ") ? header.slice(7) : ""
  if (!token) return null
  return verify(token)
}

function profileOf(userId: string): Profile {
  const row = db.prepare("select * from profiles where user_id = ?").get(userId) as Record<string, unknown> | undefined
  if (!row) {
    return { skin: "night_ops", primary: "ar_mk2", secondary: "pistol_viper", xp: 0, matches: 0, wins: 0, losses: 0, kills: 0, deaths: 0, playtime: 0 }
  }
  return {
    skin: String(row.skin), primary: String(row.primary_weapon), secondary: String(row.secondary_weapon),
    xp: Number(row.xp), matches: Number(row.matches), wins: Number(row.wins), losses: Number(row.losses),
    kills: Number(row.kills), deaths: Number(row.deaths), playtime: Number(row.playtime),
  }
}

function level(xp: number): number {
  return Math.floor(Math.sqrt(xp / 40)) + 1
}

function publicProfile(user: { id: string; username: string }): Record<string, unknown> {
  const profile = profileOf(user.id)
  const kd = profile.deaths === 0 ? profile.kills : profile.kills / profile.deaths
  return { id: user.id, username: user.username, level: level(profile.xp), kd: Math.round(kd * 100) / 100, ...profile }
}

function code(): string {
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
  let out = ""
  for (let i = 0; i < 6; i++) out += alphabet[randomBytes(1)[0] % alphabet.length]
  return out
}

function validName(value: string): boolean {
  return /^[A-Za-z0-9 _-]{3,24}$/.test(value)
}

function touch(room: Room): void {
  db.prepare(`insert into servers (id, name, mode, map, visibility, code, host, players, max_players, last_seen)
    values (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    on conflict(id) do update set players = excluded.players, last_seen = excluded.last_seen, name = excluded.name, mode = excluded.mode, map = excluded.map`).run(
    room.id, room.name, room.ruleset, room.map, room.visibility, room.code, room.hostId, liveCount(room), room.max, Date.now(),
  )
}

function dropListing(id: string): void {
  db.prepare("delete from servers where id = ?").run(id)
}

function liveCount(room: Room): number {
  let count = 0
  for (const member of room.members.values()) if (member.socket.readyState === 1) count += 1
  return count
}

function lobby(room: Room): unknown {
  return {
    type: "lobby",
    server: { id: room.id, name: room.name, code: room.visibility === "private" ? room.code : "", visibility: room.visibility, ruleset: room.ruleset, map: room.map, max: room.max, hostId: room.hostId },
    players: [...room.members.values()].filter((member) => member.socket.readyState === 1).map((member) => ({
      id: member.userId, name: member.name, ready: member.ready, host: member.userId === room.hostId, team: room.sim?.actors.get(member.userId)?.team ?? "",
    })),
  }
}

function broadcast(room: Room, payload: unknown): void {
  for (const member of room.members.values()) send(member.socket, payload)
}

function destroyRoom(room: Room, message: string): void {
  if (room.closed) return
  room.closed = true
  rooms.delete(room.id)
  dropListing(room.id)
  for (const member of room.members.values()) {
    send(member.socket, { type: "kicked", message })
    member.socket.close()
  }
}

function loadout(value: unknown, fallback: string, kind: "weapon" | "skin"): string {
  const text = String(value || "")
  if (kind === "weapon") return WEAPON_IDS.has(text) ? text : fallback
  return SKIN_IDS.has(text) ? text : fallback
}

const server = createServer(async (req, res) => {
  if (!req.url || !req.method) return json(res, 400, { error: "Bad request." })
  if (req.method === "OPTIONS") return json(res, 204, {})
  const url = new URL(req.url, `http://${req.headers.host || "localhost"}`)
  try {
    if (req.method === "GET" && url.pathname === "/api/health") return json(res, 200, { ok: true })
    if (req.method === "POST" && url.pathname === "/api/register") {
      const body = await readBody(req)
      const email = String(body.email || "").trim().toLowerCase()
      const username = String(body.username || "").trim()
      const password = String(body.password || "")
      if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return json(res, 400, { error: "Enter a valid email." })
      if (!/^[A-Za-z0-9_-]{3,16}$/.test(username)) return json(res, 400, { error: "Username must be 3 to 16 letters, numbers, _ or -." })
      if (password.length < 8) return json(res, 400, { error: "Password must be at least 8 characters." })
      const id = randomBytes(12).toString("hex")
      try {
        db.prepare("insert into users (id, email, username, password, created) values (?, ?, ?, ?, ?)").run(id, email, username, hashPassword(password), Date.now())
        db.prepare("insert into profiles (user_id, skin, primary_weapon, secondary_weapon, xp, matches, wins, losses, kills, deaths, playtime) values (?, 'night_ops', 'ar_mk2', 'pistol_viper', 0, 0, 0, 0, 0, 0, 0)").run(id)
      } catch {
        return json(res, 409, { error: "That email or username is already registered." })
      }
      const user = { id, username }
      return json(res, 200, { token: sign(user), profile: publicProfile(user) })
    }
    if (req.method === "POST" && url.pathname === "/api/login") {
      const body = await readBody(req)
      const email = String(body.email || "").trim().toLowerCase()
      const password = String(body.password || "")
      const row = db.prepare("select * from users where email = ?").get(email) as { id: string; username: string; password: string } | undefined
      if (!row || !checkPassword(password, row.password)) return json(res, 401, { error: "Email or password is wrong." })
      const user = { id: row.id, username: row.username }
      return json(res, 200, { token: sign(user), profile: publicProfile(user) })
    }
    const user = userFrom(req)
    if (req.method === "GET" && url.pathname === "/api/me") {
      if (!user) return json(res, 401, { error: "Sign in required." })
      return json(res, 200, { profile: publicProfile(user) })
    }
    if (req.method === "PUT" && url.pathname === "/api/profile") {
      if (!user) return json(res, 401, { error: "Sign in required." })
      const body = await readBody(req)
      const current = profileOf(user.id)
      const skin = loadout(body.skin, current.skin, "skin")
      const primary = loadout(body.primary, current.primary, "weapon")
      const secondary = loadout(body.secondary, current.secondary, "weapon")
      db.prepare("update profiles set skin = ?, primary_weapon = ?, secondary_weapon = ? where user_id = ?").run(skin, primary, secondary, user.id)
      return json(res, 200, { profile: publicProfile(user) })
    }
    if (req.method === "POST" && url.pathname === "/api/matches") {
      if (!user) return json(res, 401, { error: "Sign in required." })
      const body = await readBody(req)
      const win = Boolean(body.win)
      const kills = Math.max(0, Math.min(200, Number(body.kills) || 0))
      const deaths = Math.max(0, Math.min(200, Number(body.deaths) || 0))
      const seconds = Math.max(0, Math.min(3600, Number(body.seconds) || 0))
      const xp = (win ? 140 : 45) + kills * 12
      db.prepare(`update profiles set xp = xp + ?, matches = matches + 1, wins = wins + ?, losses = losses + ?, kills = kills + ?, deaths = deaths + ?, playtime = playtime + ? where user_id = ?`).run(
        xp, win ? 1 : 0, win ? 0 : 1, kills, deaths, Math.round(seconds), user.id,
      )
      return json(res, 200, { profile: publicProfile(user) })
    }
    if (req.method === "GET" && url.pathname === "/api/servers") {
      const q = url.searchParams.get("q")?.trim().toLowerCase() || ""
      const mode = url.searchParams.get("mode")?.trim().toLowerCase() || ""
      const now = Date.now()
      const rows = db.prepare("select * from servers where visibility = 'public' and last_seen > ?").all(now - TTL) as Array<Record<string, unknown>>
      const servers = rows.filter((row) => {
        if (q && !String(row.name).toLowerCase().includes(q)) return false
        if (mode && mode !== "any" && normalizeRuleset(String(row.mode)) !== normalizeRuleset(mode)) return false
        return true
      }).map((row) => ({
        id: row.id, name: row.name, mode: row.mode, map: row.map, visibility: "public",
        players: row.players, maxPlayers: row.max_players, status: "online", host: row.host, lastSeen: row.last_seen,
      }))
      return json(res, 200, { servers })
    }
    if (req.method === "GET" && url.pathname.startsWith("/api/rooms/")) {
      const roomCode = decodeURIComponent(url.pathname.split("/").pop() || "").toUpperCase()
      const row = db.prepare("select * from servers where code = ? and last_seen > ?").get(roomCode, Date.now() - TTL) as Record<string, unknown> | undefined
      if (!row || row.visibility === "public") return json(res, 404, { error: "No private server is using that room code." })
      return json(res, 200, { id: row.id, name: row.name, mode: row.mode, map: row.map, visibility: "private", players: row.players, maxPlayers: row.max_players, code: row.code, status: "online" })
    }
    if (req.method === "POST" && url.pathname === "/api/servers") {
      if (!user) return json(res, 401, { error: "Sign in required." })
      const body = await readBody(req)
      const name = String(body.name || "").trim()
      if (!validName(name)) return json(res, 400, { error: "Server name must be 3 to 24 characters: letters, numbers, spaces, _ or -." })
      const ruleset = normalizeRuleset(String(body.ruleset || "duel"))
      const visibility = String(body.visibility || "private") === "public" ? "public" : "private"
      const map = String(body.map || "dust") === "neon" ? "neon" : "dust"
      let max = ruleset === "ffa" ? Math.round(Number(body.max) || 8) : maximumPlayers(ruleset)
      max = Math.max(minimumPlayers(ruleset), Math.min(maximumPlayers(ruleset), max))
      const room: Room = { id: randomBytes(8).toString("hex"), name, code: code(), visibility, ruleset, map, max, hostId: user.id, members: new Map(), sim: null, started: false, closed: false }
      rooms.set(room.id, room)
      touch(room)
      return json(res, 200, { id: room.id, code: room.code, visibility, ruleset, map, max })
    }
    if (req.method === "DELETE" && url.pathname.startsWith("/api/servers/")) {
      if (!user) return json(res, 401, { error: "Sign in required." })
      const id = url.pathname.split("/")[3]
      const room = rooms.get(id)
      if (!room || room.hostId !== user.id) return json(res, 403, { error: "Only the host can delete this server." })
      destroyRoom(room, "The host deleted the server.")
      return json(res, 200, { ok: true })
    }
    return json(res, 404, { error: "Not found." })
  } catch (error) {
    console.error(error)
    return json(res, 500, { error: "Server error." })
  }
})

const wss = new WebSocketServer({ server, path: "/ws" })

wss.on("connection", (socket) => {
  let room: Room | null = null
  let userId = ""
  socket.on("message", (raw) => {
    let message: Record<string, unknown>
    try {
      message = JSON.parse(String(raw))
    } catch {
      return
    }
    if (message.type === "join") {
      const user = verify(String(message.token || ""))
      if (!user) return send(socket, { type: "error", message: "Sign in required." })
      const found = rooms.get(String(message.serverId || ""))
      if (!found) return send(socket, { type: "error", message: "That server is no longer online." })
      if (found.visibility === "private" && String(message.code || "").toUpperCase() !== found.code) {
        return send(socket, { type: "error", message: "Invalid room code." })
      }
      const existing = found.members.get(user.id)
      if (!existing && liveCount(found) >= found.max) return send(socket, { type: "error", message: "That server is full." })
      if (found.started && !found.sim?.actors.has(user.id)) return send(socket, { type: "error", message: "That match has already started." })
      const profile = profileOf(user.id)
      const member: Member = existing ?? {
        socket, userId: user.id, name: user.username,
        skin: loadout(message.skin, profile.skin, "skin"),
        primary: loadout(message.primary, profile.primary, "weapon") as WeaponId,
        secondary: loadout(message.secondary, profile.secondary, "weapon") as WeaponId,
        ready: false, input: blankInput(), goneAt: 0,
      }
      member.socket = socket
      member.goneAt = 0
      found.members.set(user.id, member)
      room = found
      userId = user.id
      touch(found)
      if (!found.started) broadcast(found, lobby(found))
      else send(socket, { type: "started" })
      return
    }
    if (!room || !userId) return
    const member = room.members.get(userId)
    if (!member) return
    if (message.type === "ready" && !room.started) {
      member.ready = Boolean(message.value)
      touch(room)
      broadcast(room, lobby(room))
    } else if (message.type === "start" && room.hostId === userId && !room.started) {
      const connected = [...room.members.values()].filter((item) => item.socket.readyState === 1)
      if (connected.length < minimumPlayers(room.ruleset)) {
        return send(socket, { type: "error", message: `This mode needs ${minimumPlayers(room.ruleset)} players.` })
      }
      if (connected.some((item) => !item.ready)) return send(socket, { type: "error", message: "Every player must be ready." })
      room.sim = new MatchSim(room.map, room.ruleset)
      for (const item of connected) {
        const actor = room.sim.addActor(item.userId, item.name, item.primary, item.secondary, item.skin, item.userId === room.hostId)
        actor.ready = true
        actor.host = item.userId === room.hostId
      }
      room.started = true
      touch(room)
      broadcast(room, { type: "started" })
    } else if (message.type === "kick" && room.hostId === userId && !room.started) {
      const target = room.members.get(String(message.id || ""))
      if (target && target.userId !== room.hostId) {
        send(target.socket, { type: "kicked", message: "The host removed you from the lobby." })
        target.socket.close()
        room.members.delete(target.userId)
        touch(room)
        broadcast(room, lobby(room))
      }
    } else if (message.type === "delete" && room.hostId === userId) {
      destroyRoom(room, "The host deleted the server.")
      room = null
    } else if (message.type === "input" && room.sim) {
      const input = message.input as InputState
      if (input && typeof input.yaw === "number") member.input = input
    } else if (message.type === "map" && room.hostId === userId && !room.started) {
      room.map = String(message.map) === "neon" ? "neon" : "dust"
      touch(room)
      broadcast(room, lobby(room))
    }
  })
  socket.on("close", () => {
    if (!room || !userId || room.closed) return
    const member = room.members.get(userId)
    if (!member || member.socket !== socket) return
    if (!room.started) {
      room.members.delete(userId)
      if (userId === room.hostId || liveCount(room) === 0) destroyRoom(room, "The host left and the server closed.")
      else {
        touch(room)
        broadcast(room, lobby(room))
      }
      return
    }
    member.goneAt = Date.now()
  })
})

setInterval(() => {
  const now = Date.now()
  for (const room of rooms.values()) {
    if (!room.started || !room.sim) {
      touch(room)
      continue
    }
    for (const [id, member] of room.members) {
      if (member.goneAt && now - member.goneAt > 25_000) {
        room.sim.removeActor(id)
        room.members.delete(id)
      } else       if (member.socket.readyState === 1) {
        room.sim.setInput(id, member.input)
      } else {
        room.sim.setInput(id, blankInput())
      }
    }
    room.sim.step(0.05)
    const connected = [...room.members.values()].filter((member) => member.socket.readyState === 1)
    if (room.sim.phase === "live" && connected.length < 2) room.sim.forceEnd()
    const events = room.sim.consumeEvents()
    broadcast(room, { type: "snapshot", snapshot: room.sim.snapshot(), events })
    if (now % 5000 < 60) touch(room)
  }
}, 50)

server.listen(PORT, () => {
  console.log(`DustRev backend on http://127.0.0.1:${PORT}`)
})
