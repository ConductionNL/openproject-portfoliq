// The scenarios of the change value-streams (spec op-value-streams): a value stream is a label view of the portfolio,
// with the badge Value stream · <label>, and its work items, boards, backlogs and roadmaps are the portfolio's pages
// filtered on the label. On the demo data (PLANNIQ_E2E_DEMO=1, with rake planniq:demo_streams).
const { test, expect } = require("@playwright/test");

test.describe("Value streams", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test("Open Digital workplace: only the trains, epics and features labelled Digital workplace show", async ({ page }) => {
    await page.goto("/planniq/value_streams");
    await page.getByRole("link", { name: "Digital workplace", exact: true }).click();
    await expect(page.locator('[data-test-selector="planniq-stream-badge"]')).toHaveText("Value stream · Digital workplace");
    const trains = page.locator('[data-test-selector="planniq-stream-trains"]');
    await expect(trains).toContainText("Workplace ART");
    await expect(trains).not.toContainText("Corporate services ART");
    await expect(page.locator('[data-test-selector="planniq-stream-teams"]')).toContainText("Team Lyon");
  });

  test("Its label views are the portfolio's pages filtered on the label and say so", async ({ page }) => {
    for (const [tab, selector, text] of [["work_items", "planniq-stream-work", "Mail archive"], ["boards", "planniq-stream-board", "Mail archive"],
                                         ["backlogs", "planniq-stream-backlog", "Mail archive"], ["roadmaps", "planniq-stream-roadmap", "PI 26.4"]]) {
      await page.goto(`/planniq/value_streams/digital-workplace?tab=${tab}`);
      await expect(page.locator('[data-test-selector="planniq-stream-intro"]')).toContainText("Digital workplace");
      await expect(page.locator(`[data-test-selector="${selector}"]`).first()).toContainText(text);
      await expect(page.locator(`[data-test-selector="${selector}"]`).first()).not.toContainText("Statistics database on the data platform");
    }
  });

  test("A train names its value stream on its page and on Projects", async ({ page }) => {
    await page.goto("/projects/corporate-services-art");
    await page.locator('[data-test-selector="planniq-train-stream"]').click();
    await expect(page.locator('[data-test-selector="planniq-stream-badge"]')).toHaveText("Value stream · Corporate services");
    await page.goto("/projects");
    const row = page.locator("tr").filter({ has: page.getByRole("link", { name: "Health data ART", exact: true }) });
    await expect(row).toContainText("value stream Health data for citizens");
  });
});
