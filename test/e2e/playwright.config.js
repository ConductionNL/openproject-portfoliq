// End-to-end tests of planniq against a running OpenProject, as thematiq's suite does.
//
// Environment:
//   PLANNIQ_E2E_URL       the address of OpenProject, default http://localhost:8083 (docker/compose.yml, profile both)
//   PLANNIQ_E2E_USER      an administrator, default "admin"
//   PLANNIQ_E2E_PASSWORD  that administrator's password (required)
const { defineConfig, devices } = require("@playwright/test");

module.exports = defineConfig({
  testDir: "./specs",
  outputDir: ".results/artifacts",
  globalSetup: require.resolve("./support/global-setup.js"),
  workers: 1,
  fullyParallel: false,
  retries: 0,
  timeout: 120_000,
  expect: { timeout: 15_000 },
  reporter: [["list"]],
  use: {
    baseURL: (process.env.PLANNIQ_E2E_URL || "http://localhost:8083").replace(/\/+$/, ""),
    storageState: ".auth/admin.json",
    viewport: { width: 1440, height: 1000 },
    locale: "en-GB",
    trace: "retain-on-failure",
    screenshot: "only-on-failure",
  },
  projects: [{ name: "chromium", use: { ...devices["Desktop Chrome"], viewport: { width: 1440, height: 1000 } } }],
});
