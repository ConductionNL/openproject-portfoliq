// The scenarios of the change reports (spec op-reports): tabs per kind, a searchable switcher of shared and personal
// dashboards, and a dashboard as a grid of report widgets. On the demo data (PLANNIQ_E2E_DEMO=1, with rake
// planniq:demo_dashboards). The personal dashboard it makes it deletes.
const { test, expect } = require("@playwright/test");

const run = Date.now().toString(36);

test.describe.serial("Reports", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  const names = (page) => page.locator('[data-test-selector="planniq-dashboards"] li a');

  test("Find a dashboard: typing velocity shows the dashboards with velocity in their name", async ({ page }) => {
    await page.goto("/planniq/reports");
    await expect(names(page)).toHaveCount(5);
    await page.goto("/planniq/reports?q=velocity");
    await expect(names(page).filter({ hasText: "velocity" })).toHaveCount(2);
    await expect(names(page)).toHaveCount(2);
  });

  test("Tabs per kind, and a dashboard's reports in them", async ({ page }) => {
    await page.goto("/planniq/reports");
    await expect(page.locator('[data-test-selector="planniq-dashboard-name"]')).toHaveText("Workplace ART, PI 26.4");
    const grid = page.locator('[data-test-selector="planniq-report-widgets"]');
    await expect(grid.locator('[data-widget-key="velocity"]')).toBeVisible();
    await expect(grid.locator('[data-test-selector="planniq-flow"]')).toBeVisible();
    await page.getByRole("link", { name: /Work items/ }).first().click();
    await page.goto("/planniq/reports?tab=money");
    await page.locator(".planniq-reports__picker summary").click();
    await page.getByRole("link", { name: /Portfolio money/ }).click();
    await page.goto(`${page.url()}&tab=classic`);
    await expect(page.locator('[data-widget-key="earned_value"]')).toContainText("SPI");
  });

  test("A personal dashboard of one's own", async ({ page }) => {
    await page.goto("/planniq/reports");
    await page.locator(".planniq-reports__new > summary").click();
    await page.locator('.planniq-reports__new input[name="name"]').fill(`Mine e2e ${run}`);
    await page.locator('.planniq-reports__new input[value="status"]').check();
    await page.locator(".planniq-reports__new").getByRole("button", { name: "Make it" }).click();
    await expect(page.locator('[data-test-selector="planniq-dashboard-name"]')).toHaveText(`Mine e2e ${run}`);
    await page.getByRole("button", { name: "Delete" }).click();
    await expect(page.locator('[data-test-selector="planniq-dashboards"] li a', { hasText: `Mine e2e ${run}` })).toHaveCount(0);
  });
});
