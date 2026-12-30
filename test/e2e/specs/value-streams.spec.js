// A value stream is only a label (8 November 2026, ADR 0014 and 0039): it has no page of its own. The portfolio
// Overview shows its release trains with the label each carries, the teams under them, its epics and the flow. On the
// demo data (PLANNIQ_E2E_DEMO=1, with rake planniq:demo_streams).
const { test, expect } = require("@playwright/test");

test.describe("Value streams are labels", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test("The portfolio Overview shows its trains, each with its value stream label", async ({ page }) => {
    await page.goto("/projects/digital-schleswig-holstein");
    const trains = page.locator('[data-test-selector="planniq-stream-trains"]');
    await expect(trains).toContainText("Workplace ART");
    await expect(trains).toContainText("Digital workplace");
    await expect(page.locator('[data-test-selector="planniq-stream-teams"]')).toContainText("Team Lyon");
  });

  test("A value stream has no page of its own", async ({ page }) => {
    const response = await page.goto("/value_streams");
    expect(response.status()).toBe(404);
  });

  test("A train shows its value stream as a label, not a link", async ({ page }) => {
    await page.goto("/projects/workplace-art");
    const badge = page.locator('[data-test-selector="planniq-train-stream"]');
    await expect(badge).toContainText("Digital workplace");
    await expect(page.locator('a[data-test-selector="planniq-train-stream"]')).toHaveCount(0);
  });
});
