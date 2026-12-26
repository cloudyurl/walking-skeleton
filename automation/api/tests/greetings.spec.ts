import { expect, test } from '@playwright/test'

test('lists greetings from the database @smoke', async ({ request }) => {
  const response = await request.get('/api/greetings')
  expect(response.status()).toBe(200)
  const body = await response.json()
  expect(body.length).toBeGreaterThan(0)
  for (const greeting of body) {
    expect(greeting).toEqual({
      id: expect.any(Number),
      message: expect.any(String),
      createdAt: expect.stringMatching(/^\d{4}-\d{2}-\d{2}T/),
    })
  }
})

test('returns one greeting by id', async ({ request }) => {
  const response = await request.get('/api/greetings/1')
  expect(response.status()).toBe(200)
  expect((await response.json()).id).toBe(1)
})

test('unknown and malformed ids return problem details', async ({ request }) => {
  for (const [id, status] of [['999999', 404], ['abc', 400]] as const) {
    const response = await request.get(`/api/greetings/${id}`)
    expect(response.status()).toBe(status)
    expect(response.headers()['content-type']).toContain('application/problem+json')
    const body = await response.json()
    expect(body.correlationId).toBe(response.headers()['x-correlation-id'])
    expect(JSON.stringify(body)).not.toMatch(/exception|java\./i)
  }
})
