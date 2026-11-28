import { apiBase, token } from "./lib.ts"

export type LobbyPlayer = { id: string; name: string; ready: boolean; host: boolean; team: string }
export type LobbyState = {
  server: { id: string; name: string; code: string; visibility: string; ruleset: string; map: string; max: number; hostId: string }
  players: LobbyPlayer[]
}
export type NetSnapshot = {
  phase: string
  time: number
  overtime: boolean
  countdown: number
  winner: string
  actors: Array<{
    id: string
    name: string
    team: string
    x: number
    y: number
    z: number
    yaw: number
    pitch: number
    crouch: number
    hp: number
    alive: boolean
    kills: number
    deaths: number
    weapon: string
    mag: number
    reserve: number
    aim: number
    skin: string
    reload: boolean
  }>
}

export class RoomClient {
  private socket: WebSocket | null = null
  lobby: LobbyState | null = null
  onLobby: (lobby: LobbyState) => void = () => undefined
  onStarted: () => void = () => undefined
  onSnapshot: (snapshot: NetSnapshot, events: Array<Record<string, unknown>>) => void = () => undefined
  onError: (message: string) => void = () => undefined
  onKicked: (message: string) => void = () => undefined

  connect(serverId: string, code: string, loadout: { skin: string; primary: string; secondary: string }): void {
    const base = apiBase()
    if (!base) throw new Error("The multiplayer backend is not configured. Set the backend URL in Settings.")
    this.socket = new WebSocket(base.replace(/^http/, "ws") + "/ws")
    this.socket.onopen = () => {
      this.send({ type: "join", token: token(), serverId, code, ...loadout })
    }
    this.socket.onmessage = (event) => {
      const message = JSON.parse(String(event.data)) as Record<string, unknown>
      if (message.type === "lobby") {
        this.lobby = message as unknown as LobbyState
        this.onLobby(this.lobby)
      } else if (message.type === "started") this.onStarted()
      else if (message.type === "snapshot") this.onSnapshot(message.snapshot as NetSnapshot, (message.events as Array<Record<string, unknown>>) || [])
      else if (message.type === "error") this.onError(String(message.message || "Request failed."))
      else if (message.type === "kicked") this.onKicked(String(message.message || "Removed from the server."))
    }
    this.socket.onerror = () => this.onError("The connection to the server failed.")
  }

  send(payload: unknown): void {
    if (this.socket?.readyState === WebSocket.OPEN) this.socket.send(JSON.stringify(payload))
  }

  close(): void {
    this.socket?.close()
    this.socket = null
  }
}
