import { useEffect, useState } from 'react'
import { ApiError, apiGet, type ApiResult, type Greeting } from './api'

type State =
  | { status: 'loading' }
  | { status: 'ready'; result: ApiResult<Greeting[]> }
  | { status: 'error'; message: string; correlationId: string | null }

export function App() {
  const [state, setState] = useState<State>({ status: 'loading' })
  const [attempt, setAttempt] = useState(0)

  useEffect(() => {
    const controller = new AbortController()
    apiGet<Greeting[]>('/api/greetings', controller.signal)
      .then((result) => setState({ status: 'ready', result }))
      .catch((error: unknown) => {
        if (controller.signal.aborted) return
        setState({
          status: 'error',
          message: error instanceof Error ? error.message : 'Unexpected error',
          correlationId: error instanceof ApiError ? error.correlationId : null,
        })
      })
    return () => controller.abort()
  }, [attempt])

  const reload = () => {
    setState({ status: 'loading' })
    setAttempt((n) => n + 1)
  }

  return (
    <main>
      <h1>Walking Skeleton</h1>
      {state.status === 'loading' && <p role="status">Loading greetings…</p>}
      {state.status === 'error' && (
        <div role="alert">
          <p>{state.message}</p>
          {state.correlationId && (
            <p>
              Correlation ID: <code data-testid="correlation-id">{state.correlationId}</code>
            </p>
          )}
        </div>
      )}
      {state.status === 'ready' && (
        <>
          <ul aria-label="Greetings">
            {state.result.data.map((greeting) => (
              <li key={greeting.id}>{greeting.message}</li>
            ))}
          </ul>
          <dl>
            <dt>Correlation ID</dt>
            <dd data-testid="correlation-id">{state.result.correlationId}</dd>
            <dt>Trace ID</dt>
            <dd data-testid="trace-id">{state.result.traceId ?? 'not available'}</dd>
          </dl>
        </>
      )}
      <button type="button" onClick={reload} disabled={state.status === 'loading'}>
        Reload
      </button>
    </main>
  )
}
