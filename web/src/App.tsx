import { useEffect, useRef, useState, type ReactNode } from "react"
import { NavLink, Navigate, Route, Routes, useLocation, useNavigate } from "react-router-dom"
import { BrowserRouter } from "react-router-dom"
import { rulesLabel } from "../../shared/content.ts"
import type { Difficulty } from "../../shared/ai.ts"
import { GameHost, type HudState } from "./game/host.ts"
import { api, apiBase, loadLocalProfile, loadSettings, playSound, saveLocalProfile, saveSettings, setApiBase, setToken, token, SKINS, WEAPONS, type Profile, type Settings } from "./lib.ts"
import { RoomClient, type LobbyState } from "./net.ts"
import { session } from "./session.ts"

const emptyHud: HudState = {
  mode: "boot", phase: "", time: 0, countdown: 0, hp: 100, mag: 0, reserve: 0, weapon: "",
  kills: 0, deaths: 0, score: "", feed: [], board: [], winner: "", hit: false, paused: false, message: "", selfId: "",
}

export function App() {
  return (
    <BrowserRouter>
      <Shell />
    </BrowserRouter>
  )
}

function Shell() {
  const location = useLocation()
  const [host, setHost] = useState<GameHost | null>(null)
  const [hud, setHud] = useState<HudState>(emptyHud)
  const [profile, setProfile] = useState<Profile>(loadLocalProfile())
  const playing = hud.mode === "play"
  const [preview, setPreview] = useState({ skin: profile.skin, weapon: profile.primary })
  useEffect(() => {
    const onPreview = (event: Event) => setPreview((event as CustomEvent<{ skin: string; weapon: string }>).detail)
    window.addEventListener("dustrev-preview", onPreview)
    return () => window.removeEventListener("dustrev-preview", onPreview)
  }, [])
  useEffect(() => {
    const canvas = document.querySelector("canvas.world")
    if (!(canvas instanceof HTMLCanvasElement)) return
    const game = new GameHost(canvas)
    game.onHud = setHud
    const boot = document.getElementById("boot")
    boot?.classList.add("hidden")
    void game.start().then(() => setHost(game)).catch((error) => {
      const message = document.getElementById("boot-msg")
      if (message) message.textContent = error instanceof Error ? error.message : "DustRev could not start the graphics device."
      boot?.classList.remove("hidden")
    })
    return () => game.dispose()
  }, [])
  useEffect(() => {
    if (!host || playing) return
    if (location.pathname === "/locker") void host.showLocker(preview.skin, preview.weapon)
    else if (location.pathname !== "/play") void host.showMenu()
  }, [host, location.pathname, preview.skin, preview.weapon, playing])
  useEffect(() => {
    const onMatch = (event: Event) => {
      const detail = (event as CustomEvent<{ win: boolean; kills: number; deaths: number; seconds: number }>).detail
      if (token()) {
        void api<{ profile: Profile }>("/api/matches", { method: "POST", body: JSON.stringify(detail) }).then((body) => setProfile(body.profile)).catch(() => undefined)
        return
      }
      const next = { ...loadLocalProfile() }
      next.matches += 1
      next.wins += detail.win ? 1 : 0
      next.losses += detail.win ? 0 : 1
      next.kills += detail.kills
      next.deaths += detail.deaths
      next.playtime += Math.round(detail.seconds)
      next.xp += (detail.win ? 140 : 45) + detail.kills * 12
      next.level = Math.floor(Math.sqrt(next.xp / 40)) + 1
      next.kd = next.deaths === 0 ? next.kills : Math.round((next.kills / next.deaths) * 100) / 100
      saveLocalProfile(next)
      setProfile(next)
    }
    window.addEventListener("dustrev-match", onMatch)
    return () => window.removeEventListener("dustrev-match", onMatch)
  }, [])
  useEffect(() => {
    if (!token()) return
    void api<{ profile: Profile }>("/api/me").then((body) => setProfile(body.profile)).catch(() => setToken(""))
  }, [])
  return (
    <>
      <canvas className="world" />
      <div className="shell">
        {!playing && (
          <nav className="nav">
            <div className="brand">DUSTREV</div>
            <NavLink to="/" end>HOME</NavLink>
            <NavLink to="/play">PLAY</NavLink>
            <NavLink to="/multiplayer">MULTIPLAYER</NavLink>
            <NavLink to="/locker">LOCKER</NavLink>
            <NavLink to="/profile">PROFILE</NavLink>
            <NavLink to="/settings">SETTINGS</NavLink>
          </nav>
        )}
        <Routes>
          <Route path="/" element={<Home />} />
          <Route path="/play" element={<Play host={host} hud={hud} profile={profile} />} />
          <Route path="/multiplayer" element={<Multiplayer profile={profile} />} />
          <Route path="/locker" element={<Locker profile={profile} setProfile={setProfile} />} />
          <Route path="/profile" element={<ProfilePage profile={profile} setProfile={setProfile} />} />
          <Route path="/settings" element={<SettingsPage />} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </div>
      {playing && <Hud hud={hud} host={host} />}
    </>
  )
}

function Home() {
  return (
    <main className="stage">
      <section className="panel">
        <h1>DUSTREV</h1>
        <p className="muted">A browser first-person shooter. Fight REVENANT in the arena, or open a server for other operators.</p>
        <div className="stack">
          <NavLink className="primary" to="/play">PLAY</NavLink>
          <NavLink className="primary" to="/multiplayer">MULTIPLAYER</NavLink>
          <NavLink className="primary" to="/locker">LOCKER</NavLink>
          <NavLink className="primary" to="/profile">PROFILE</NavLink>
          <NavLink className="primary" to="/settings">SETTINGS</NavLink>
        </div>
      </section>
    </main>
  )
}

function Play({ host, hud, profile }: { host: GameHost | null; hud: HudState; profile: Profile }) {
  const [map, setMap] = useState("dust")
  const [difficulty, setDifficulty] = useState<Difficulty>("normal")
  const [name, setName] = useState(profile.username || "OPERATOR")
  const started = hud.mode === "play"
  useEffect(() => {
    if (!host || started) return
    if (session.room) void host.playOnline(session.room, session.selfId, session.map)
  }, [host, started])
  return (
    <main className="stage">
      {!started && (
        <section className="panel">
          <h1>PLAY</h1>
          <p className="muted">First to 10 eliminations. REVENANT hunts you for five minutes, then sudden death on a tie.</p>
          <div className="stack">
            <label className="field">Operator name<input value={name} maxLength={16} onChange={(event) => setName(event.target.value)} /></label>
            <div className="row">
              {(["dust", "neon"] as const).map((id) => <button key={id} className={map === id ? "choice on" : "choice"} onClick={() => setMap(id)}>{id === "dust" ? "DUST ARENA" : "NEON FACILITY"}</button>)}
            </div>
            <div className="row">
              {(["easy", "normal", "hard", "insane"] as const).map((id) => <button key={id} className={difficulty === id ? "choice on" : "choice"} onClick={() => setDifficulty(id)}>{id.toUpperCase()}</button>)}
            </div>
            <button className="primary" onClick={() => {
              playSound("ui_click", "ui")
              const setup = { map, difficulty, name: name.trim() || "OPERATOR", skin: profile.skin, primary: profile.primary, secondary: profile.secondary }
              session.offline = setup
              session.room = null
              void host?.playOffline(setup)
            }}>ENTER ARENA</button>
          </div>
        </section>
      )}
    </main>
  )
}

function Hud({ hud, host }: { hud: HudState; host: GameHost | null }) {
  const navigate = useNavigate()
  const [board, setBoard] = useState(false)
  const settings = loadSettings()
  useEffect(() => {
    const down = (event: KeyboardEvent) => {
      if (event.code === "Tab") {
        event.preventDefault()
        setBoard(true)
      }
    }
    const up = (event: KeyboardEvent) => {
      if (event.code === "Tab") setBoard(false)
    }
    window.addEventListener("keydown", down)
    window.addEventListener("keyup", up)
    return () => {
      window.removeEventListener("keydown", down)
      window.removeEventListener("keyup", up)
    }
  }, [])
  const clock = `${Math.floor(hud.time / 60)}:${String(Math.floor(hud.time % 60)).padStart(2, "0")}`
  return (
    <div className="hud" style={{ ["--cross" as string]: settings.crosshair }}>
      <div className={`hit ${hud.hit ? "on" : ""}`} />
      {hud.phase !== "end" && <div className="cross"><i /><i /><i /><i /></div>}
      <div className="top">
        <span>{hud.phase === "countdown" ? Math.ceil(hud.countdown) : clock}</span>
        <span>{hud.score}</span>
      </div>
      <div className="feed">{hud.feed.map((line, index) => <div key={`${line}-${index}`}>{line}</div>)}</div>
      <div className="bottom">
        <div>
          <div className="hp">{Math.max(0, Math.round(hud.hp))}</div>
          <div className="muted">{hud.weapon}</div>
        </div>
        <div>
          <div className="hp">{hud.mag}</div>
          <div className="muted">{hud.reserve} reserve</div>
        </div>
      </div>
      {hud.message && hud.phase !== "end" && !hud.paused && <div className="pause panel"><p>{hud.message}</p></div>}
      {(hud.paused || hud.phase === "end") && (
        <div className="pause panel">
          <h1>{hud.phase === "end" ? hud.winner : "PAUSED"}</h1>
          {hud.phase !== "end" && <button className="primary" onClick={() => host?.resume()}>RESUME</button>}
          <button className="primary" onClick={() => {
            session.room?.close()
            session.room = null
            session.offline = null
            host?.leave()
            navigate("/play")
          }}>LEAVE</button>
        </div>
      )}
      {board && (
        <div className="board panel">
          {hud.board.map((row) => <div className="server" key={row.name}><span>{row.name}</span><span>{row.team}</span><span>{row.kills}</span><span>{row.deaths}</span></div>)}
        </div>
      )}
    </div>
  )
}

function Multiplayer({ profile }: { profile: Profile }) {
  const navigate = useNavigate()
  const [servers, setServers] = useState<Array<Record<string, unknown>>>([])
  const [query, setQuery] = useState("")
  const [mode, setMode] = useState("any")
  const [error, setError] = useState(apiBase() ? "" : "The multiplayer backend is not configured. Set the backend URL in Settings.")
  const [lobby, setLobby] = useState<LobbyState | null>(null)
  const [name, setName] = useState(`${profile.username || "Operator"}'s server`.slice(0, 24))
  const [visibility, setVisibility] = useState("public")
  const [ruleset, setRuleset] = useState("duel")
  const [map, setMap] = useState("dust")
  const [max, setMax] = useState(8)
  const [code, setCode] = useState("")
  const roomRef = useRef<RoomClient | null>(null)
  const configured = Boolean(apiBase())
  const refresh = async () => {
    if (!apiBase()) return setError("The multiplayer backend is not configured. Set the backend URL in Settings.")
    try {
      const body = await api<{ servers: Array<Record<string, unknown>> }>(`/api/servers?q=${encodeURIComponent(query)}&mode=${mode}`)
      setServers(body.servers)
      setError("")
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : "Could not load servers.")
    }
  }
  useEffect(() => { void refresh() }, [])
  const connect = (serverId: string, roomCode: string, nextMap: string) => {
    if (!token()) return setError("Create an account and sign in before joining multiplayer.")
    const room = new RoomClient()
    room.onLobby = setLobby
    room.onError = setError
    room.onKicked = (message) => {
      setLobby(null)
      setError(message)
      room.close()
    }
    room.onStarted = () => {
      session.room = room
      session.selfId = profile.id
      session.map = room.lobby?.server.map || nextMap
      session.offline = null
      navigate("/play")
    }
    roomRef.current = room
    room.connect(serverId, roomCode, { skin: profile.skin, primary: profile.primary, secondary: profile.secondary })
  }
  if (lobby) {
    const mine = lobby.players.find((player) => player.id === profile.id)
    const host = mine?.host
    return (
      <main className="stage">
        <section className="panel wide">
          <h1>{lobby.server.name}</h1>
          <p className="muted">{rulesLabel(lobby.server.ruleset)} · {lobby.server.map === "neon" ? "Neon Facility" : "Dust Arena"} · {lobby.server.visibility.toUpperCase()} {lobby.server.code ? `· ${lobby.server.code}` : ""}</p>
          <p className="error">{error}</p>
          {lobby.players.map((player) => (
            <div className="server" key={player.id}>
              <span>{player.name}{player.host ? " · HOST" : ""}</span>
              <span>{player.ready ? "READY" : "NOT READY"}</span>
              <span />
              <span />
              {host && !player.host ? <button className="ghost" onClick={() => roomRef.current?.send({ type: "kick", id: player.id })}>REMOVE</button> : <span />}
            </div>
          ))}
          <div className="row">
            <button className="ghost" onClick={() => roomRef.current?.send({ type: "ready", value: !mine?.ready })}>{mine?.ready ? "UNREADY" : "READY"}</button>
            {host && <button className="ghost" onClick={() => roomRef.current?.send({ type: "map", map: lobby.server.map === "dust" ? "neon" : "dust" })}>CHANGE MAP</button>}
            {host && <button className="primary" onClick={() => roomRef.current?.send({ type: "start" })}>START MATCH</button>}
            {host && <button className="ghost" onClick={() => { void api(`/api/servers/${lobby.server.id}`, { method: "DELETE" }).catch((reason) => setError(reason instanceof Error ? reason.message : "Delete failed.")) }}>DELETE SERVER</button>}
            <button className="ghost" onClick={() => { roomRef.current?.close(); roomRef.current = null; setLobby(null) }}>LEAVE LOBBY</button>
          </div>
        </section>
      </main>
    )
  }
  return (
    <main className="stage">
      <section className="panel wide">
        <h1>MULTIPLAYER</h1>
        <p className="muted">Public servers are registered with the backend. Private servers stay hidden and open with a six-character room code.</p>
        <p className="error">{error}</p>
        <div className="row">
          <input placeholder="Search" value={query} onChange={(event) => setQuery(event.target.value)} />
          <select value={mode} onChange={(event) => setMode(event.target.value)}>
            <option value="any">ANY MODE</option>
            <option value="duel">1v1</option>
            <option value="duo">2v2</option>
            <option value="stack">2v1</option>
            <option value="ffa">FREE FOR ALL</option>
          </select>
          <button className="ghost" onClick={() => void refresh()}>REFRESH</button>
          <button className="ghost" disabled={!configured} onClick={() => {
            const open = servers.find((server) => Number(server.players) < Number(server.maxPlayers))
            if (!open) return setError("No public server has a free slot.")
            connect(String(open.id), "", String(open.map || "dust"))
          }}>QUICK JOIN</button>
        </div>
        <div style={{ marginTop: 18 }}>
          {servers.map((server) => (
            <div className="server" key={String(server.id)}>
              <span>{String(server.name)}</span>
              <span>{rulesLabel(String(server.mode))}</span>
              <span>{String(server.players)}/{String(server.maxPlayers)}</span>
              <span>{String(server.status)}</span>
              <button className="ghost" onClick={() => connect(String(server.id), "", String(server.map || "dust"))}>JOIN</button>
            </div>
          ))}
          {!servers.length && <p className="muted">No public servers are online.</p>}
        </div>
        <h2>CREATE SERVER</h2>
        <div className="stack">
          <label className="field">Server name<input value={name} onChange={(event) => setName(event.target.value)} /></label>
          <div className="row">
            <button className={visibility === "public" ? "choice on" : "choice"} onClick={() => setVisibility("public")}>PUBLIC</button>
            <button className={visibility === "private" ? "choice on" : "choice"} onClick={() => setVisibility("private")}>PRIVATE</button>
          </div>
          <div className="row">
            {[["duel", "1v1"], ["duo", "2v2"], ["stack", "2v1"], ["ffa", "FREE FOR ALL"]].map(([id, label]) => <button key={id} className={ruleset === id ? "choice on" : "choice"} onClick={() => setRuleset(id)}>{label}</button>)}
          </div>
          <div className="row">
            <button className={map === "dust" ? "choice on" : "choice"} onClick={() => setMap("dust")}>DUST ARENA</button>
            <button className={map === "neon" ? "choice on" : "choice"} onClick={() => setMap("neon")}>NEON FACILITY</button>
          </div>
          {ruleset === "ffa" && <label className="field">Maximum players<input type="number" min={2} max={8} value={max} onChange={(event) => setMax(Number(event.target.value))} /></label>}
          <button className="primary" disabled={!configured} onClick={() => {
            void api<{ id: string; code: string; map: string }>("/api/servers", { method: "POST", body: JSON.stringify({ name, visibility, ruleset, map, max }) })
              .then((body) => connect(body.id, body.code, body.map))
              .catch((reason) => setError(reason instanceof Error ? reason.message : "Could not create the server."))
          }}>CREATE SERVER</button>
        </div>
        <h2>JOIN WITH ROOM CODE</h2>
        <div className="row">
          <input value={code} maxLength={6} placeholder="ROOM CODE" onChange={(event) => setCode(event.target.value.toUpperCase())} />
          <button className="ghost" disabled={!configured} onClick={() => {
            void api<{ id: string; map: string }>(`/api/rooms/${code}`).then((body) => connect(body.id, code, body.map || "dust")).catch((reason) => setError(reason instanceof Error ? reason.message : "No server uses that code."))
          }}>JOIN</button>
        </div>
      </section>
    </main>
  )
}

function Locker({ profile, setProfile }: { profile: Profile; setProfile: (profile: Profile) => void }) {
  const [weapon, setWeapon] = useState(profile.primary)
  const save = async (next: Profile) => {
    saveLocalProfile(next)
    setProfile(next)
    if (token()) {
      const body = await api<{ profile: Profile }>("/api/profile", { method: "PUT", body: JSON.stringify({ skin: next.skin, primary: next.primary, secondary: next.secondary }) })
      setProfile(body.profile)
    }
  }
  return (
    <main className="stage">
      <section className="panel">
        <h1>LOCKER</h1>
        <p className="muted">Drag across the view to rotate the weapon. Equipped weapons are used in the next match.</p>
        <div className="stack">
          {WEAPONS.map((item) => (
            <button key={item.id} className={weapon === item.id ? "choice on" : "choice"} onClick={() => { setWeapon(item.id); window.dispatchEvent(new CustomEvent("dustrev-preview", { detail: { skin: profile.skin, weapon: item.id } })) }}>
              {item.name} · {item.category}
            </button>
          ))}
          <div className="row">
            <button className="primary" onClick={() => void save({ ...profile, primary: weapon })}>EQUIP PRIMARY</button>
            <button className="ghost" onClick={() => void save({ ...profile, secondary: weapon })}>EQUIP SECONDARY</button>
          </div>
          <p className="muted">Primary {WEAPONS.find((item) => item.id === profile.primary)?.name} · Secondary {WEAPONS.find((item) => item.id === profile.secondary)?.name}</p>
          {SKINS.map((skin) => (
            <button key={skin.id} className={profile.skin === skin.id ? "choice on" : "choice"} onClick={() => { window.dispatchEvent(new CustomEvent("dustrev-preview", { detail: { skin: skin.id, weapon } })); void save({ ...profile, skin: skin.id }) }}>{skin.name}</button>
          ))}
        </div>
      </section>
    </main>
  )
}

function ProfilePage({ profile, setProfile }: { profile: Profile; setProfile: (profile: Profile) => void }) {
  const [email, setEmail] = useState("")
  const [username, setUsername] = useState(profile.username)
  const [password, setPassword] = useState("")
  const [error, setError] = useState("")
  const authed = Boolean(token() && profile.id)
  const submit = (path: "register" | "login") => {
    void api<{ token: string; profile: Profile }>(`/api/${path}`, { method: "POST", body: JSON.stringify({ email, username, password }) })
      .then((body) => {
        setToken(body.token)
        saveLocalProfile(body.profile)
        setProfile(body.profile)
        setError("")
      })
      .catch((reason) => setError(reason instanceof Error ? reason.message : "Request failed."))
  }
  return (
    <main className="stage">
      <section className="panel">
        <h1>{profile.username || "OPERATOR"}</h1>
        <p className="muted">Level {profile.level} · {profile.xp} XP</p>
        <div className="server"><span>Matches</span><span>{profile.matches}</span><span>Wins</span><span>{profile.wins}</span><span>{profile.losses} losses</span></div>
        <div className="server"><span>Kills</span><span>{profile.kills}</span><span>Deaths</span><span>{profile.deaths}</span><span>K/D {profile.kd}</span></div>
        <p className="muted">Playtime {Math.floor(profile.playtime / 60)}m {profile.playtime % 60}s</p>
        {!authed && (
          <div className="stack">
            <p className="muted">Guest progress stays in this browser. An account saves it on the backend and is required for multiplayer.</p>
            <label className="field">Email<input value={email} onChange={(event) => setEmail(event.target.value)} /></label>
            <label className="field">Username<input value={username} onChange={(event) => setUsername(event.target.value)} /></label>
            <label className="field">Password<input type="password" value={password} onChange={(event) => setPassword(event.target.value)} /></label>
            <p className="error">{error}</p>
            <button className="primary" onClick={() => submit("register")}>CREATE ACCOUNT</button>
            <button className="ghost" onClick={() => submit("login")}>LOG IN</button>
          </div>
        )}
        {authed && <button className="ghost" onClick={() => { setToken(""); const guest = loadLocalProfile(); guest.id = ""; setProfile(guest) }}>LOG OUT</button>}
        {!authed && <button className="ghost" onClick={() => { const next = { ...profile, username: username.trim() || "OPERATOR" }; saveLocalProfile(next); setProfile(next) }}>SAVE GUEST NAME</button>}
      </section>
    </main>
  )
}

function SettingsPage() {
  const [settings, setSettings] = useState<Settings>(loadSettings())
  const [apiUrl, setApiUrl] = useState(localStorage.getItem("dustrev-api") ?? apiBase())
  const update = (patch: Partial<Settings>) => {
    const next = { ...settings, ...patch, preset: patch.preset || "custom" }
    if (patch.preset && patch.preset !== "custom") Object.assign(next, loadSettings())
    setSettings(next)
    saveSettings(next)
  }
  const preset = (id: Settings["preset"]) => {
    const next = id === "custom" ? { ...settings, preset: "custom" as const } : { ...loadSettings(), ...presetValues(id), preset: id }
    setSettings(next)
    saveSettings(next)
  }
  return (
    <main className="stage">
      <section className="panel wide">
        <h1>SETTINGS</h1>
        <h2>GRAPHICS</h2>
        <div className="row">
          {(["low", "medium", "high", "ultra"] as const).map((id) => <button key={id} className={settings.preset === id ? "choice on" : "choice"} onClick={() => preset(id)}>{id.toUpperCase()}</button>)}
        </div>
        <Field label={`Resolution scale ${settings.renderScale.toFixed(2)}`}><input type="range" min={0.5} max={1} step={0.05} value={settings.renderScale} onChange={(event) => update({ renderScale: Number(event.target.value) })} /></Field>
        <Field label="Shadows"><input type="checkbox" checked={settings.shadows} onChange={(event) => update({ shadows: event.target.checked })} /></Field>
        <Field label="Ambient occlusion"><input type="checkbox" checked={settings.ao} onChange={(event) => update({ ao: event.target.checked })} /></Field>
        <Field label="Anti-aliasing"><input type="checkbox" checked={settings.aa} onChange={(event) => update({ aa: event.target.checked })} /></Field>
        <Field label="Texture quality">
          <select value={settings.texture} onChange={(event) => update({ texture: event.target.value as Settings["texture"] })}>
            <option value="low">LOW</option>
            <option value="medium">MEDIUM</option>
            <option value="high">HIGH</option>
          </select>
        </Field>
        <Field label={`Bloom ${settings.bloom.toFixed(2)}`}><input type="range" min={0} max={0.5} step={0.02} value={settings.bloom} onChange={(event) => update({ bloom: Number(event.target.value) })} /></Field>
        <Field label={`FPS limit ${settings.fpsLimit || "uncapped"}`}><input type="range" min={0} max={144} step={1} value={settings.fpsLimit} onChange={(event) => update({ fpsLimit: Number(event.target.value) })} /></Field>
        <h2>GAMEPLAY</h2>
        <Field label={`Mouse sensitivity ${settings.sensitivity.toFixed(2)}`}><input type="range" min={0.2} max={3} step={0.05} value={settings.sensitivity} onChange={(event) => update({ sensitivity: Number(event.target.value) })} /></Field>
        <Field label={`Field of view ${settings.fov}`}><input type="range" min={70} max={110} step={1} value={settings.fov} onChange={(event) => update({ fov: Number(event.target.value) })} /></Field>
        <Field label="Crosshair"><input value={settings.crosshair} onChange={(event) => update({ crosshair: event.target.value })} /></Field>
        <Field label="Camera shake"><input type="checkbox" checked={settings.shake} onChange={(event) => update({ shake: event.target.checked })} /></Field>
        <h2>AUDIO</h2>
        <Field label="Master"><input type="range" min={0} max={1} step={0.01} value={settings.master} onChange={(event) => update({ master: Number(event.target.value) })} /></Field>
        <Field label="Music"><input type="range" min={0} max={1} step={0.01} value={settings.music} onChange={(event) => update({ music: Number(event.target.value) })} /></Field>
        <Field label="Effects"><input type="range" min={0} max={1} step={0.01} value={settings.sfx} onChange={(event) => update({ sfx: Number(event.target.value) })} /></Field>
        <Field label="Weapons"><input type="range" min={0} max={1} step={0.01} value={settings.weapons} onChange={(event) => update({ weapons: Number(event.target.value) })} /></Field>
        <h2>BACKEND</h2>
        <p className="muted">Graphics apply the next time a scene loads. The website and the multiplayer backend are deployed separately. Leave the backend URL empty on a public site until that server is running.</p>
        <div className="row">
          <input value={apiUrl} placeholder="https://your-server.example.com" onChange={(event) => setApiUrl(event.target.value)} />
          <button className="ghost" onClick={() => { setApiBase(apiUrl); setSettings(loadSettings()) }}>SAVE BACKEND URL</button>
        </div>
      </section>
    </main>
  )
}

function presetValues(id: string): Partial<Settings> {
  if (id === "low") return { renderScale: 0.7, shadows: false, shadowSize: 512, ao: false, bloom: 0, aa: false, texture: "low" }
  if (id === "medium") return { renderScale: 0.85, shadows: true, shadowSize: 1024, ao: false, bloom: 0.16, aa: true, texture: "medium" }
  if (id === "ultra") return { renderScale: 1, shadows: true, shadowSize: 4096, ao: true, bloom: 0.36, aa: true, texture: "high" }
  return { renderScale: 1, shadows: true, shadowSize: 2048, ao: true, bloom: 0.28, aa: true, texture: "high" }
}

function Field({ label, children }: { label: string; children: ReactNode }) {
  return <label className="field">{label}{children}</label>
}
