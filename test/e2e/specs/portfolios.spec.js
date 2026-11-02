// The scenarios of the change portfolios (specs op-portfolios, op-portfolio-page): planniq's Portfolios page with
// its five tabs and the portfolio backlog, items folded over what is under them, and a portfolio's own page. On the
// demo data (PLANNIQ_E2E_DEMO=1).
const { test, expect } = require("@playwright/test");

// The row of the backlog whose name is exactly this (notes mention other rows by name).
const row = (page, name) => page.locator("#planniq-portfolio-backlog tr").filter({ has: page.getByRole("link", { name, exact: true }) });

test.describe("Portfolios", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test("Open Portfolios: five tabs and the backlog of Digital Schleswig-Holstein with owner, ways of working and budget", async ({ page }) => {
    await page.goto("/planniq/portfolios");
    await expect(page.locator('[data-test-selector="planniq-portfolio-tabs"] a')).toHaveCount(5);
    await expect(page.locator('[data-test-selector="planniq-portfolio-tabs"] a').first()).toContainText("All");
    const list = page.locator("#planniq-portfolio-backlog");
    await expect(list.getByRole("columnheader", { name: "Owner" })).toBeVisible();
    await expect(list.getByRole("columnheader", { name: "Budget" })).toBeVisible();
    const art = row(page, "Data centre move Kiel");
    await expect(art).toBeVisible();
    await expect(art.locator(".planniq-way").first()).toBeVisible();
    await expect(art.locator(".planniq-lead__name")).toBeVisible();
  });

  test("Items start folded and open their trains and projects one step in", async ({ page }) => {
    await page.goto("/planniq/portfolios");
    const child = row(page, "Server migration Kiel");
    await expect(child).toBeHidden();
    const art = row(page, "Data centre move Kiel");
    await art.locator("button[aria-expanded]").first().click();
    await expect(child).toBeVisible();
    expect(Number(await child.getAttribute("data-level"))).toBe(Number(await art.getAttribute("data-level")) + 1);
  });

  test("The other tabs: goals, trains, programs; the kanban comes with PI planning", async ({ page }) => {
    await page.goto("/planniq/portfolios?tab=goals");
    await expect(page.locator('[data-test-selector="planniq-goal"]', { hasText: "Digital sovereignty" })).toBeVisible();
    await page.goto("/planniq/portfolios?tab=trains");
    await expect(page.locator('[data-test-selector="planniq-portfolio-trains"]')).toContainText("Workplace ART");
    await page.goto("/planniq/portfolios?tab=programs");
    await expect(page.locator('[data-test-selector="planniq-portfolio-programs"]')).toContainText("Data centre move Kiel");
    await page.goto("/planniq/portfolios?tab=kanban");
    await expect(page.locator('[data-test-selector="planniq-portfolio-kanban"]')).toBeVisible();
  });

  test("Open a portfolio: its page shows its purpose and its items", async ({ page }) => {
    await page.goto("/planniq/portfolios");
    await page.locator("#planniq-portfolio-backlog").getByRole("link", { name: "Digital Schleswig-Holstein", exact: true }).click();
    await expect(page.locator('[data-test-selector="planniq-portfolio"]')).toBeVisible();
    await expect(page.locator('[data-test-selector="planniq-portfolio-purpose"]')).toContainText("digital strategy of the state");
    await expect(page.locator('[data-test-selector="planniq-portfolio-items"]')).toContainText("Data centre move Kiel");
    await expect(page.locator('[data-test-selector="planniq-portfolio-goals"]')).toContainText("Digital sovereignty");
  });
});
