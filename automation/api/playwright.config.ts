import { defineConfig } from '@playwright/test'

// BASE_URL selects the environment: local compose by default, staging or prod in CI.
export default defineConfig({
  testDir: './tests',
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 1 : 0,
  reporter: [['list'], ['html', { open: 'never' }], ['junit', { outputFile: 'test-results/junit.xml' }]],
  use: { baseURL: process.env.BASE_URL ?? 'http://localhost:8088' },
})
