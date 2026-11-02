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
    await expect(names(page)).toHaveCount(4);
    await page.locator("#dashboard-search").fill("velocity");
    await page.locator("#dashboard-search").press("Enter");
    await expect(names(page)).toHaveText(["Team Core velocity and flow", "Velocity of the Workplace ART"]);
  });

  test("Tabs per kind, and a dashboard is a grid of report widgets", async ({ page }) => {
    await page.goto("/planniq/reports?tab=money");
    await expect(names(page)).toHaveText(["Portfolio money"]);
    const grid = page.locator('[data-test-selector="planniq-report-widgets"]');
    await expect(grid.locator("[data-widget-key]")).toHaveCount(3);
    await expect(grid.locator('[data-widget-key="earned_value"]')).toContainText("SPI · CPI");
    await page.goto("/planniq/reports?tab=agile");
    await expect(names(page).first()).toBeVisible();
    await expect(page.locator('[data-widget-key="velocity"]')).toBeVisible();
  });

  test("A personal dashboard of one's own", async ({ page }) => {
    await page.goto("/planniq/reports");
    await page.locator(".planniq-reports__new summary").click();
    await page.locator('.planniq-reports__new input[name="name"]').fill(`Mine e2e ${run}`);
    await page.locator('.planniq-reports__new input[value="status"]').check();
    await page.locator(".planniq-reports__new").getByRole("button", { name: "Make it" }).click();
    await expect(page.locator('[data-test-selector="planniq-dashboard-name"]')).toHaveText(`Mine e2e ${run}`);
    await page.goto("/planniq/reports?tab=mine");
    await expect(names(page)).toContainText([`Mine e2e ${run}`]);
    await page.getByRole("link", { name: `Mine e2e ${run}` }).click();
    await page.getByRole("button", { name: "Delete" }).click();
    await expect(page.getByRole("link", { name: `Mine e2e ${run}` })).toHaveCount(0);
  });
});
