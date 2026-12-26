import { randomBytes } from 'node:crypto'
import { expect, test } from '@playwright/test'

test('echoes a valid correlation id @smoke', async ({ request }) => {
  const id = `api-${randomBytes(8).toString('hex')}`
  const response = await request.get('/api/greetings', { headers: { 'X-Correlation-ID': id } })
  expect(response.headers()['x-correlation-id']).toBe(id)
})

test('replaces an unsafe correlation id', async ({ request }) => {
  const response = await request.get('/api/greetings', { headers: { 'X-Correlation-ID': '<script>x</script>' } })
  expect(response.headers()['x-correlation-id']).toMatch(/^[0-9a-f-]{36}$/)
})

test('continues the trace started by the caller', async ({ request }) => {
  const traceId = randomBytes(16).toString('hex')
  const response = await request.get('/api/greetings', {
    headers: { traceparent: `00-${traceId}-${randomBytes(8).toString('hex')}-01` },
  })
  expect(response.headers()['x-trace-id']).toBe(traceId)
})

test('runs the expected build @smoke', async ({ request }) => {
  const body = await (await request.get('/api/version')).json()
  expect(body.commit).toBeTruthy()
  // CI sets this after a deploy to prove the new build is the one answering.
  if (process.env.EXPECTED_COMMIT) expect(body.commit).toBe(process.env.EXPECTED_COMMIT)
})

test('management endpoints are not public @smoke', async ({ request }) => {
  for (const path of ['/actuator/health', '/actuator/prometheus', '/api/actuator/env']) {
    const response = await request.get(path)
    expect(await response.text()).not.toMatch(/jvm_memory|"status":"UP"|propertySources/)
  }
})

test('sends security headers', async ({ request }) => {
  const headers = (await request.get('/')).headers()
  expect(headers['content-security-policy']).toContain("default-src 'self'")
  expect(headers['x-content-type-options']).toBe('nosniff')
  expect(headers['x-frame-options']).toBe('DENY')
  expect(headers.server ?? '').not.toMatch(/\d/)
})
