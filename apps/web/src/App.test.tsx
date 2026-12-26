import { cleanup, fireEvent, render, screen } from '@testing-library/react'
import { afterEach, expect, test, vi } from 'vitest'
import { App } from './App'

afterEach(() => {
  cleanup()
  vi.unstubAllGlobals()
})

const greeting = { id: 1, message: 'Hello from the DB', createdAt: '2026-01-01T00:00:00Z' }

test('shows greetings and the IDs returned by the API', async () => {
  const fetchMock = vi.fn(async (_path: string, init: RequestInit) => {
    const sent = init.headers as Record<string, string>
    return Response.json([greeting], {
      headers: { 'X-Correlation-ID': sent['X-Correlation-ID']!, 'X-Trace-ID': 'abc123' },
    })
  })
  vi.stubGlobal('fetch', fetchMock)
  render(<App />)

  expect(await screen.findByText('Hello from the DB')).toBeTruthy()
  expect(screen.getByTestId('trace-id').textContent).toBe('abc123')
  const sent = fetchMock.mock.calls[0]![1].headers as Record<string, string>
  expect(sent['X-Correlation-ID']).toMatch(/^web-[0-9a-f]{32}$/)
  expect(sent.traceparent).toMatch(/^00-[0-9a-f]{32}-[0-9a-f]{16}-01$/)
  expect(screen.getByTestId('correlation-id').textContent).toBe(sent['X-Correlation-ID'])
})

test('shows the correlation ID on failure and recovers on reload', async () => {
  const fetchMock = vi
    .fn()
    .mockResolvedValueOnce(new Response('{}', { status: 500, headers: { 'X-Correlation-ID': 'failed-request' } }))
    .mockResolvedValueOnce(Response.json([greeting]))
  vi.stubGlobal('fetch', fetchMock)
  render(<App />)

  expect((await screen.findByRole('alert')).textContent).toContain('failed-request')
  fireEvent.click(screen.getByRole('button', { name: 'Reload' }))
  expect(await screen.findByText('Hello from the DB')).toBeTruthy()
})

test('reports an unreachable API', async () => {
  vi.stubGlobal('fetch', vi.fn().mockRejectedValue(new TypeError('network')))
  render(<App />)
  expect((await screen.findByRole('alert')).textContent).toContain('could not be reached')
})
