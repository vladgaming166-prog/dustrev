export type Surface = "concrete" | "metal" | "glass" | "dirt"

export type WeaponId = "ar_mk2" | "sniper_longbow" | "pistol_viper" | "smg_ripple" | "shotgun_breach"

export type WeaponDef = {
  id: WeaponId
  name: string
  category: string
  blurb: string
  damage: number
  headMult: number
  rpm: number
  automatic: boolean
  mag: number
  reserve: number
  reload: number
  shell: boolean
  pellets: number
  spreadStand: number
  spreadMove: number
  spreadAir: number
  spreadCrouch: number
  spreadAds: number
  recoilPitch: number[]
  recoilYaw: number[]
  range: number
  falloffStart: number
  falloffMin: number
  adsFov: number
  viewKick: number
  sound: string
  model: string
  viewScale: number
  viewPos: [number, number, number]
  viewRot: [number, number, number]
}

export const WEAPONS: WeaponDef[] = [
  {
    id: "ar_mk2", name: "MK-II Rifle", category: "Assault Rifle",
    blurb: "Balanced automatic rifle with a climbing recoil pattern.",
    damage: 22, headMult: 1.8, rpm: 620, automatic: true, mag: 30, reserve: 90, reload: 2.15, shell: false, pellets: 1,
    spreadStand: 0.32, spreadMove: 1.35, spreadAir: 2.5, spreadCrouch: 0.2, spreadAds: 0.1,
    recoilPitch: [0.34, 0.42, 0.5, 0.58, 0.62, 0.55, 0.48, 0.52],
    recoilYaw: [0, 0.06, -0.04, 0.1, -0.12, 0.14, -0.16, 0.12],
    range: 90, falloffStart: 38, falloffMin: 0.72, adsFov: 70, viewKick: 0.045, sound: "shot_ar",
    model: "/assets/models/weapons/blaster-a.glb", viewScale: 1, viewPos: [0.18, -0.22, 0.48], viewRot: [0, 0, 0],
  },
  {
    id: "sniper_longbow", name: "Longbow", category: "Sniper Rifle",
    blurb: "Bolt rifle. A headshot is final. Stay still when you fire.",
    damage: 80, headMult: 2.05, rpm: 46, automatic: false, mag: 5, reserve: 20, reload: 2.7, shell: false, pellets: 1,
    spreadStand: 0.02, spreadMove: 2.4, spreadAir: 4, spreadCrouch: 0.01, spreadAds: 0,
    recoilPitch: [2.5], recoilYaw: [0.18],
    range: 160, falloffStart: 90, falloffMin: 0.9, adsFov: 28, viewKick: 0.12, sound: "shot_sniper",
    model: "/assets/models/ph/bolt_action_rifle_7_62/bolt_action_rifle_7_62_1k.gltf",
    viewScale: 1, viewPos: [0.16, -0.2, 0.42], viewRot: [0, Math.PI / 2, 0],
  },
  {
    id: "pistol_viper", name: "Viper", category: "Pistol",
    blurb: "Fast sidearm with a sharp kick and reliable headshot damage.",
    damage: 28, headMult: 1.9, rpm: 380, automatic: false, mag: 12, reserve: 48, reload: 1.5, shell: false, pellets: 1,
    spreadStand: 0.42, spreadMove: 1.5, spreadAir: 2.7, spreadCrouch: 0.28, spreadAds: 0.16,
    recoilPitch: [0.9], recoilYaw: [0.12],
    range: 60, falloffStart: 28, falloffMin: 0.7, adsFov: 78, viewKick: 0.06, sound: "shot_pistol",
    model: "/assets/models/ph/service_pistol/service_pistol_1k.gltf",
    viewScale: 1.15, viewPos: [0.16, -0.18, 0.38], viewRot: [0, Math.PI / 2, 0],
  },
  {
    id: "smg_ripple", name: "Ripple", category: "SMG",
    blurb: "Very high fire rate. Strong up close, wide when you sprint.",
    damage: 15, headMult: 1.5, rpm: 920, automatic: true, mag: 32, reserve: 96, reload: 1.85, shell: false, pellets: 1,
    spreadStand: 0.72, spreadMove: 2.05, spreadAir: 3.3, spreadCrouch: 0.48, spreadAds: 0.34,
    recoilPitch: [0.18, 0.2, 0.24, 0.22, 0.26, 0.2, 0.23, 0.21],
    recoilYaw: [0.02, -0.08, 0.1, -0.12, 0.14, -0.1, 0.08, -0.06],
    range: 48, falloffStart: 16, falloffMin: 0.5, adsFov: 74, viewKick: 0.03, sound: "shot_smg",
    model: "/assets/models/weapons/blaster-j.glb", viewScale: 1, viewPos: [0.16, -0.2, 0.42], viewRot: [0, 0, 0],
  },
  {
    id: "shotgun_breach", name: "Breach", category: "Shotgun",
    blurb: "Eight-pellet pump shotgun. Devastating inside a room.",
    damage: 12, headMult: 1.35, rpm: 78, automatic: false, mag: 6, reserve: 24, reload: 0.55, shell: true, pellets: 8,
    spreadStand: 2.8, spreadMove: 4.2, spreadAir: 5.5, spreadCrouch: 2.2, spreadAds: 2,
    recoilPitch: [1.7], recoilYaw: [0.2],
    range: 28, falloffStart: 7, falloffMin: 0.22, adsFov: 78, viewKick: 0.1, sound: "shot_shotgun",
    model: "/assets/models/weapons/blaster-n.glb", viewScale: 1, viewPos: [0.18, -0.22, 0.46], viewRot: [0, 0, 0],
  },
]

export function weaponById(id: string): WeaponDef {
  return WEAPONS.find((weapon) => weapon.id === id) ?? WEAPONS[0]
}

export type SkinId = "night_ops" | "ghost_white" | "carbon" | "neon_edge" | "warden"

export type SkinDef = {
  id: SkinId
  name: string
  blurb: string
  tint: [number, number, number]
  emissive: [number, number, number]
}

export const SKINS: SkinDef[] = [
  { id: "night_ops", name: "Night Ops", blurb: "Matte black armor with a neon visor.", tint: [0.22, 0.24, 0.23], emissive: [0.02, 0.12, 0.06] },
  { id: "ghost_white", name: "Ghost White", blurb: "White plate over black joints.", tint: [0.86, 0.88, 0.86], emissive: [0.02, 0.03, 0.03] },
  { id: "carbon", name: "Carbon", blurb: "Dark graphite with a brushed metal edge.", tint: [0.42, 0.44, 0.45], emissive: [0.03, 0.05, 0.04] },
  { id: "neon_edge", name: "Neon Edge", blurb: "Black shell cut by green light.", tint: [0.16, 0.18, 0.17], emissive: [0.05, 0.45, 0.18] },
  { id: "warden", name: "Warden", blurb: "Polished steel plates and a pale visor.", tint: [0.62, 0.66, 0.64], emissive: [0.04, 0.05, 0.05] },
]

export function skinById(id: string): SkinDef {
  return SKINS.find((skin) => skin.id === id) ?? SKINS[0]
}

export type Ruleset = "duel" | "duo" | "stack" | "ffa"

export function normalizeRuleset(id: string): Ruleset {
  if (id === "duo" || id === "2v2") return "duo"
  if (id === "stack" || id === "2v1") return "stack"
  if (id === "ffa" || id === "free_for_all") return "ffa"
  return "duel"
}

export function rulesLabel(id: string): string {
  const ruleset = normalizeRuleset(id)
  if (ruleset === "duo") return "2v2"
  if (ruleset === "stack") return "2v1"
  if (ruleset === "ffa") return "FREE FOR ALL"
  return "1v1"
}

export function usesTeams(id: string): boolean {
  return normalizeRuleset(id) !== "ffa"
}

export function minimumPlayers(id: string): number {
  const ruleset = normalizeRuleset(id)
  if (ruleset === "duo") return 4
  if (ruleset === "stack") return 3
  return 2
}

export function maximumPlayers(id: string): number {
  const ruleset = normalizeRuleset(id)
  if (ruleset === "duo") return 4
  if (ruleset === "stack") return 3
  if (ruleset === "ffa") return 8
  return 2
}

export type Team = "A" | "B" | "F"

export function assignTeam(ruleset: string, counts: Record<Team, number>): Team {
  const id = normalizeRuleset(ruleset)
  if (id === "ffa") return "F"
  if (id === "stack") return counts.A < 2 ? "A" : "B"
  return counts.A <= counts.B ? "A" : "B"
}

export const SCORE_LIMIT = 10
export const MATCH_SECONDS = 300
export const PLAYER_HP = 100
