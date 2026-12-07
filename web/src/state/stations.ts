import type { DirectoryEnsemble, Service } from '../api/types'

/** A playable audio service */
export interface Station {
  host: string
  port: number
  sid: number
  label: string
  ensembleLabel: string
  /** e.g. "HE-AAC-v2 · 72 kbit/s" */
  format: string
}

export const ensembleLabel = (e: DirectoryEnsemble): string =>
  e.label?.trim() || `Ensemble ${e.host}:${e.port}`

export const serviceLabel = (s: Service): string =>
  s.label?.trim() || `Service 0x${s.sid.toString(16).toUpperCase().padStart(4, '0')}`

const audioComponent = (s: Service) => s.components.find((c) => c.audio_codec !== null)

/** Audio services of an ensemble, sorted by label */
export function stationsOf(e: DirectoryEnsemble): Station[] {
  return e.services
    .filter((s) => audioComponent(s) !== undefined)
    .map((s) => {
      const fmt = audioComponent(s)?.audio_format
      return {
        host: e.host,
        port: e.port,
        sid: s.sid,
        label: serviceLabel(s),
        ensembleLabel: ensembleLabel(e),
        format: fmt ? `${fmt.codec} · ${fmt.bitrate} kbit/s` : '',
      }
    })
    .sort((a, b) => a.label.localeCompare(b.label))
}

export const sameStation = (a: Station | null, b: Station | null): boolean =>
  !!a && !!b && a.host === b.host && a.port === b.port && a.sid === b.sid
