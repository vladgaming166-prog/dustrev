import type { Difficulty } from "../../shared/ai.ts"
import type { RoomClient } from "./net.ts"

export type OfflineSetup = {
  map: string
  difficulty: Difficulty
  name: string
  skin: string
  primary: string
  secondary: string
}

export const session: { room: RoomClient | null; selfId: string; map: string; offline: OfflineSetup | null } = {
  room: null,
  selfId: "",
  map: "dust",
  offline: null,
}
