export type AdminSocialPlatform =
  | 'feather'
  | 'fliptok'
  | 'picstagram'
  | 'skypic'
  | 'skypic-stories'
  | 'weazel-news'
export type AdminSocialPost = {
  id: string
  author: string
  body: string
  title?: string
  createdAt: string | number
  profileId?: string
  displayName?: string
  status: string
  media: { url: string; type: 'photo' | 'video' | 'audio' }[]
  expiresAt?: number
}
export type AdminSocialPosts = {
  items: AdminSocialPost[]
  hasMore: boolean
  accounts: {
    id: string
    handle: string
    displayName: string
    accountId: number
  }[]
}

export type AdminPhoneActivity = {
  id: string
  actorName: string
  actorSource: number
  imei: string
  phoneNumber: string
  category: string
  action: string
  status: string
  details: Record<string, unknown>
  createdAt: string | number
}

export type AdminPhoneActivityQuery = {
  source?: number
  imei?: string
  category?: string
  beforeId?: string
}

export type AdminPhoneActivities = {
  items: AdminPhoneActivity[]
  hasMore: boolean
  nextBeforeId?: string
}

export type AdminStats = {
  accounts: number
  activeDevices: number
  auditEntries: number
  auditToday: number
  callsToday: number
  devices: number
  linkedDevices: number
  messagesToday: number
  online: number
  simDevices: number
}

export type AdminPlayerSummary = {
  deviceCount: number
  grade: number
  identifier: string
  job: string
  name: string
  onDuty: boolean
  phoneNumber: string | null
  serverName: string
  source: number
}

export type AdminDevice = {
  account: {
    email: string
    id: number
    passwordAvailable: boolean
  } | null
  apps: {
    claimed: string[]
    revision: number
    uninstalled: string[]
  }
  createdAt: string
  imei: string
  name: string
  number: string | null
  security: {
    enabled: boolean
    failedAttempts: number
    length: number | null
    lockedUntil: number
  }
  simRegistered: boolean
  simType: string | null
  updatedAt: string
}

export type AdminPlayerDetail = {
  birthdate: string
  devices: AdminDevice[]
  firstName: string
  identifier: string
  job: {
    grade: number
    gradeLabel: string
    label: string
    name: string
    onDuty: boolean
  }
  lastName: string
  money: {
    bank: number
    cash: number
    currency: string
  }
  name: string
  serverName: string
  source: number
}

export type AdminAuditEntry = {
  action: string
  actorName: string
  createdAt: string
  details: Record<string, unknown>
  deviceImei: string | null
  id: number
  targetIdentifier: string
  targetSource: number | null
}

export type AdminBootstrap = {
  audit: AdminAuditEntry[]
  disabledApps: string[]
  players: AdminPlayerSummary[]
  stats: AdminStats
}

export type AdminCredential = {
  email: string
  password: string
}

export type AdminMessageActivity = {
  body: string
  createdAt: string
  direction: 'incoming' | 'outgoing'
  id: string
  messageType: string
  otherNumber: string
  readAt: string | null
}

export type AdminCallActivity = {
  answeredAt: string | null
  direction: 'incoming' | 'outgoing'
  durationSeconds: number
  endedAt: string | null
  id: string
  otherNumber: string
  startedAt: string
  status: string
}

export type AdminActivityResponse =
  | { entries: AdminMessageActivity[]; kind: 'messages' }
  | { entries: AdminCallActivity[]; kind: 'calls' }

export type AdminConfiguratorField = {
  configured?: boolean
  label: string
  path: string
  structure?: AdminConfiguratorStructure
  scope: 'config' | 'media'
  sensitive: boolean
  type: 'boolean' | 'json' | 'number' | 'string' | 'stringOrFalse'
  value: unknown
}

export type AdminConfiguratorStructure =
  | {
      kind: 'list'
      items: AdminConfiguratorStructure[]
      template?: AdminConfiguratorStructure
    }
  | {
      entryDefault?: unknown
      fields: Record<string, AdminConfiguratorStructure>
      kind: 'table'
      mutableKeys?: boolean
      callbackKeys?: boolean
      template?: AdminConfiguratorStructure
    }
  | {
      entries: Array<{
        key: number | string
        keyType: 'number' | 'string'
        structure: AdminConfiguratorStructure
      }>
      keyType?: 'number' | 'string'
      kind: 'map'
      template?: AdminConfiguratorStructure
    }
  | {
      kind: 'value'
      valueType: 'boolean' | 'number' | 'string'
    }
  | {
      kind: 'optionalString'
    }
  | {
      kind: 'vector'
      vectorType: 'vector2' | 'vector3' | 'vector4'
    }

export type AdminConfiguratorSection = {
  fields: AdminConfiguratorField[]
  id: string
  label: string
  scope: 'config' | 'media'
}

export type AdminConfigurator = {
  enabled: boolean
  revision: number
  sections: AdminConfiguratorSection[]
  updatedAt: string | null
  updatedBy: string | null
}

export type AdminConfiguratorChange = {
  path: string
  scope: 'config' | 'media'
  value: unknown
}

export type AdminCustomTone = {
  byteSize: number
  createdAt: string
  createdBy: string
  durationMs: number
  id: string
  label: string
  mimeType: string
  source: 'config' | 'database'
  toneType: 'notification' | 'ringtone'
}

export type AdminCustomToneCreate = {
  durationMs: number
  label: string
  mimeType: string
  payload: string
  toneType: 'notification' | 'ringtone'
}

export type AdminWebhookMode = 'file' | 'inherit' | 'disabled' | 'custom'

export type AdminWebhookOptions = {
  FooterIconUrl: string
  FeatherIconUrl: string
  PagesIconUrl: string
  MarketplaceIconUrl: string
  PicstagramIconUrl: string
  FlipTokIconUrl: string
  SkyPicIconUrl: string
  WeazelNewsIconUrl: string
  VideoMaxBytes: number
  Enabled: boolean
  CameraPhotoImageOnly: boolean
  Username: string
  AvatarUrl: string
  QueueLimit: number
  MaxAttempts: number
}

export type AdminWebhookEndpoint = {
  path: string
  category: string
  audience: 'admin' | 'public'
  mode: AdminWebhookMode
  effectiveMode: Exclude<AdminWebhookMode, 'file'>
  configured: boolean
}

export type AdminWebhooks = {
  revision: number
  settings: AdminWebhookOptions
  defaults: AdminWebhookOptions
  endpoints: AdminWebhookEndpoint[]
}

export type AdminWebhookChange = {
  path: string
  mode?: AdminWebhookMode
  url?: string
  value?: boolean | number | string
}
