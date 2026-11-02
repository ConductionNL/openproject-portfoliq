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

  test("A value stream is a label: it opens in its portfolio, whose menu leads to the label's views", async ({ page }) => {
    await page.goto("/planniq/value_streams/digital-workplace");
    const boards = page.locator("#main-menu a", { hasText: /^\s*Boards/ }).first();
    await expect(boards).toHaveAttribute("href", "/planniq/value_streams/digital-workplace?tab=boards");
    await boards.click();
    await expect(page.locator('[data-test-selector="planniq-stream-board"]').first()).toContainText("Mail archive");
    await page.goto("/projects/digital-schleswig-holstein");
    await expect(page.locator("#main-menu a", { hasText: /^\s*Boards/ }).first()).toHaveAttribute("href", /\/projects\/digital-schleswig-holstein\/boards/);
  });

  test("The label's views as the boards draw them: sections, a lane per train, the backlogs the SAFe way, a roadmap by PI", async ({ page }) => {
    await page.goto("/planniq/value_streams/digital-workplace");
    await expect(page.locator('[data-test-selector="planniq-stream-flow"]')).toBeVisible();
    await expect(page.locator('[data-test-selector="planniq-stream-attributes"]')).toContainText("Digital Schleswig-Holstein");
    await page.goto("/planniq/value_streams/digital-workplace?tab=work_items&kind=risks");
    await expect(page.locator('[data-test-selector="planniq-stream-kinds"] [aria-current="page"]')).toContainText("Risks");
    await expect(page.locator(".planniq-stream__section")).toHaveCount(1);
    await page.goto("/planniq/value_streams/digital-workplace?tab=boards");
    await expect(page.locator('[data-test-selector="planniq-lane"] .planniq-lane__title').first()).toHaveText("Workplace ART");
    await page.goto("/planniq/value_streams/digital-workplace?tab=backlogs");
    await expect(page.locator('[data-test-selector="planniq-stream-epic-backlog"]')).toContainText("Release 16.5");
    await page.goto("/planniq/value_streams/digital-workplace?tab=roadmaps");
    await expect(page.locator(".planniq-stream__road-head")).toContainText("PI 26.4");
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
