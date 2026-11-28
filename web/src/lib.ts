import { SKINS, WEAPONS, type SkinId, type WeaponId } from "../../shared/content.ts"

export type Settings = {
  preset: "low" | "medium" | "high" | "ultra" | "custom"
  renderScale: number
  shadows: boolean
  shadowSize: number
  ao: boolean
  bloom: number
  aa: boolean
  texture: "low" | "medium" | "high"
  fpsLimit: number
  sensitivity: number
  fov: number
  shake: boolean
  crosshair: string
  master: number
  music: number
  sfx: number
  weapons: number
}

const PRESETS: Record<string, Pick<Settings, "renderScale" | "shadows" | "shadowSize" | "ao" | "bloom" | "aa" | "texture">> = {
  low: { renderScale: 0.7, shadows: false, shadowSize: 512, ao: false, bloom: 0, aa: false, texture: "low" },
  medium: { renderScale: 0.85, shadows: true, shadowSize: 1024, ao: false, bloom: 0.16, aa: true, texture: "medium" },
  high: { renderScale: 1, shadows: true, shadowSize: 2048, ao: true, bloom: 0.28, aa: true, texture: "high" },
  ultra: { renderScale: 1, shadows: true, shadowSize: 4096, ao: true, bloom: 0.36, aa: true, texture: "high" },
}

export const defaultSettings = (): Settings => ({
  preset: "high",
  ...PRESETS.high,
  fpsLimit: 0,
  sensitivity: 1,
  fov: 90,
  shake: true,
  crosshair: "#3dff8a",
  master: 0.85,
  music: 0.4,
  sfx: 0.8,
  weapons: 0.85,
})

export function loadSettings(): Settings {
  try {
    const raw = localStorage.getItem("dustrev-settings")
    if (!raw) return defaultSettings()
    return { ...defaultSettings(), ...JSON.parse(raw) }
  } catch {
    return defaultSettings()
  }
}

export function saveSettings(settings: Settings): void {
  localStorage.setItem("dustrev-settings", JSON.stringify(settings))
}

export function applyPreset(id: string): Settings {
  const current = loadSettings()
  const preset = PRESETS[id]
  if (!preset) return { ...current, preset: "custom" }
  const next = { ...current, ...preset, preset: id as Settings["preset"] }
  saveSettings(next)
  return next
}

export type Profile = {
  id: string
  username: string
  email?: string
  level: number
  xp: number
  matches: number
  wins: number
  losses: number
  kills: number
  deaths: number
  playtime: number
  kd: number
  skin: string
  primary: string
  secondary: string
}

const guest = (): Profile => ({
  id: "", username: localStorage.getItem("dustrev-guest") || "", level: 1, xp: 0, matches: 0, wins: 0, losses: 0,
  kills: 0, deaths: 0, playtime: 0, kd: 0, skin: "night_ops", primary: "ar_mk2", secondary: "pistol_viper",
})

export function loadLocalProfile(): Profile {
  try {
    const raw = localStorage.getItem("dustrev-local-profile")
    return raw ? { ...guest(), ...JSON.parse(raw) } : guest()
  } catch {
    return guest()
  }
}

export function saveLocalProfile(profile: Profile): void {
  localStorage.setItem("dustrev-local-profile", JSON.stringify(profile))
  if (profile.username) localStorage.setItem("dustrev-guest", profile.username)
}

export function apiBase(): string {
  const saved = localStorage.getItem("dustrev-api")
  if (saved != null && saved !== "") return saved.replace(/\/$/, "")
  if (saved === "") return ""
  const baked = import.meta.env.VITE_API_URL || ""
  if (baked) return baked.replace(/\/$/, "")
  if (location.hostname === "localhost" || location.hostname === "127.0.0.1") return "http://127.0.0.1:8787"
  return ""
}

export function setApiBase(url: string): void {
  localStorage.setItem("dustrev-api", url.trim().replace(/\/$/, ""))
}

export function token(): string {
  return localStorage.getItem("dustrev-token") || ""
}

export function setToken(value: string): void {
  if (value) localStorage.setItem("dustrev-token", value)
  else localStorage.removeItem("dustrev-token")
}

export async function api<T>(path: string, options: RequestInit = {}): Promise<T> {
  const base = apiBase()
  if (!base) throw new Error("The multiplayer backend is not configured. Set the backend URL in Settings.")
  const headers = new Headers(options.headers)
  headers.set("content-type", "application/json")
  if (token()) headers.set("authorization", `Bearer ${token()}`)
  let response: Response
  try {
    response = await fetch(base + path, { ...options, headers })
  } catch {
    throw new Error("Could not reach the multiplayer backend.")
  }
  const body = await response.json().catch(() => ({}))
  if (!response.ok) throw new Error(body.error || `Request failed (${response.status}).`)
  return body as T
}

let music: HTMLAudioElement | null = null

export function playSound(name: string, bus: "sfx" | "weapons" | "ui" = "sfx"): void {
  const settings = loadSettings()
  const busVolume = bus === "weapons" ? settings.weapons : bus === "ui" ? settings.sfx : settings.sfx
  const audio = new Audio(`/assets/audio/${name}.wav`)
  audio.volume = Math.max(0, Math.min(1, settings.master * busVolume))
  audio.play().catch(() => undefined)
}

export function playMusic(name: "music_menu" | "music_arena"): void {
  const settings = loadSettings()
  if (music) {
    music.pause()
    music = null
  }
  music = new Audio(`/assets/audio/${name}.wav`)
  music.loop = true
  music.volume = Math.max(0, Math.min(1, settings.master * settings.music))
  music.play().catch(() => undefined)
}

export function stopMusic(): void {
  if (music) music.pause()
  music = null
}

export { SKINS, WEAPONS }
export type { SkinId, WeaponId }
