export interface Greeting {
  id: number
  message: string
  createdAt: string
}

export interface ApiResult<T> {
  data: T
  correlationId: string
  traceId: string | null
}

export class ApiError extends Error {
  constructor(
    message: string,
    readonly correlationId: string,
  ) {
    super(message)
    this.name = 'ApiError'
  }
}

const hex = (bytes: number) =>
  Array.from(crypto.getRandomValues(new Uint8Array(bytes)), (b) => b.toString(16).padStart(2, '0')).join('')

/**
 * Starts the correlation ID and the W3C trace in the browser, so the first
 * click and the last SQL query share the same identifiers.
 */
export async function apiGet<T>(path: string, signal?: AbortSignal): Promise<ApiResult<T>> {
  const correlationId = `web-${hex(16)}`
  let response: Response
  try {
    response = await fetch(path, {
      signal: signal ?? null,
      headers: {
        Accept: 'application/json',
        'X-Correlation-ID': correlationId,
        traceparent: `00-${hex(16)}-${hex(8)}-01`,
      },
    })
  } catch (cause) {
    if (signal?.aborted) throw cause
    throw new ApiError('The API could not be reached.', correlationId)
  }
  const id = response.headers.get('X-Correlation-ID') ?? correlationId
  if (!response.ok) throw new ApiError(`The API returned an error (${response.status}).`, id)
  return { data: (await response.json()) as T, correlationId: id, traceId: response.headers.get('X-Trace-ID') }
}
