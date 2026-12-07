import type { DirectoryEnsemble, DynamicLabel, Slide, Status } from './types'

export class ApiError extends Error {}

/** Client for an EDInbark server. `base` empty: same origin as the web app. */
export class Api {
  readonly base: string

  constructor(base: string) {
    this.base = base.trim().replace(/\/+$/, '')
  }

  private url(path: string): string {
    return `${this.base}${path}`
  }

  private servicePath(host: string, port: number, sid: number): string {
    return `/api/v1/sources/${encodeURIComponent(host)}/${port}/services/${sid}`
  }

  async ensembles(signal?: AbortSignal): Promise<DirectoryEnsemble[]> {
    let res: Response
    try {
      res = await fetch(this.url('/ensembles'), { signal })
    } catch (e) {
      if (e instanceof DOMException && e.name === 'AbortError') throw e
      throw new ApiError(`Server not reachable (${this.base || 'this site'})`)
    }
    if (!res.ok) throw new ApiError(`Ensemble directory: HTTP ${res.status}`)
    return (await res.json()) as DirectoryEnsemble[]
  }

  streamUrl(host: string, port: number, sid: number): string {
    return this.url(`${this.servicePath(host, port, sid)}/stream.aac`)
  }

  /** `md5` makes the URL change with the image, so caches never show an old one */
  slideUrl(host: string, port: number, sid: number, md5: string): string {
    return this.url(`${this.servicePath(host, port, sid)}/sls?v=${md5}`)
  }

  /** Live events of a service. Reconnects by itself, call `close()` when done */
  serviceEvents(host: string, port: number, sid: number, handlers: EventHandlers): EventSource {
    const es = new EventSource(this.url(`${this.servicePath(host, port, sid)}/events`))
    const on = <T>(name: string, handler?: (data: T) => void) => {
      if (!handler) return
      es.addEventListener(name, (e) => {
        try {
          handler(JSON.parse((e as MessageEvent<string>).data) as T)
        } catch {
          // malformed event: ignore
        }
      })
    }
    on('status', handlers.status)
    on('dl', handlers.dl)
    on('sls', handlers.sls)
    return es
  }
}

export interface EventHandlers {
  status?: (status: Status) => void
  dl?: (dl: DynamicLabel) => void
  sls?: (slide: Slide) => void
}
