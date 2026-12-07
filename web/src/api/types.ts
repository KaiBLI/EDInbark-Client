// Types for the EDInbark server API - see api/openapi.yaml

export type AudioCodec = 'aac' | 'mp2'

export interface AudioFormat {
  kind: AudioCodec
  codec: string
  samplerate: number
  bitrate: number
  channels: number
  sbr: boolean
  ps: boolean
}

export interface ServiceComponent {
  scid: number
  subchannel_id: number | null
  language: string | null
  user_apps: string[]
  audio_codec: AudioCodec | null
  audio_format: AudioFormat | null
}

export interface Service {
  sid: number
  label: string | null
  short_label: string | null
  components: ServiceComponent[]
}

export interface Ensemble {
  eid: number | null
  label: string | null
  short_label: string | null
  complete: boolean
  services: Service[]
}

export interface DirectoryEnsemble extends Ensemble {
  host: string
  port: number
}

export interface Status {
  state: 'connecting' | 'connected' | 'disconnected'
  reason?: string
}

export interface DlPlusTag {
  kind: string
  value: string
}

export interface DynamicLabel {
  scid: number
  label: string
  dl_plus?: DlPlusTag[]
}

export interface Slide {
  scid: number
  mimetype: string
  md5: string
  len: number
}
