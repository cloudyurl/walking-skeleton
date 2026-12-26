import AxeBuilder from '@axe-core/playwright'
import { expect, test } from '@playwright/test'

test('shows greetings from the database @smoke', async ({ page }) => {
  await page.goto('/')
  await expect(page.getByRole('heading', { name: 'Walking Skeleton' })).toBeVisible()
  await expect(page.getByRole('list', { name: 'Greetings' }).getByRole('listitem').first()).toBeVisible()
})

test('shows the correlation and trace ids the API actually used', async ({ page }) => {
  const responsePromise = page.waitForResponse('**/api/greetings')
  await page.goto('/')
  const response = await responsePromise
  const sent = response.request().headers()
  expect(response.headers()['x-correlation-id']).toBe(sent['x-correlation-id'])
  expect(sent.traceparent).toContain(response.headers()['x-trace-id'])
  await expect(page.getByTestId('correlation-id')).toHaveText(sent['x-correlation-id']!)
})

test('each reload gets a new correlation id', async ({ page }) => {
  await page.goto('/')
  const id = page.getByTestId('correlation-id')
  const first = await id.innerText()
  await page.getByRole('button', { name: 'Reload' }).click()
  await expect(id).not.toHaveText(first)
})

test('an API failure shows an error with a correlation id, then recovers', async ({ page }) => {
  await page.route('**/api/greetings', (route) => route.fulfill({ status: 503, body: '{}' }))
  await page.goto('/')
  await expect(page.getByRole('alert')).toContainText('503')
  await expect(page.getByTestId('correlation-id')).toHaveText(/^web-/)
  await page.unroute('**/api/greetings')
  await page.getByRole('button', { name: 'Reload' }).click()
  await expect(page.getByRole('list', { name: 'Greetings' })).toBeVisible()
})

test('has no detectable accessibility violations', async ({ page }) => {
  await page.goto('/')
  await expect(page.getByRole('list', { name: 'Greetings' })).toBeVisible()
  expect((await new AxeBuilder({ page }).analyze()).violations).toEqual([])
})
