// The scenarios of the change money-and-time (specs op-budgets, op-finances): Finances with budget, spent and forecast
// per project and its state, a project's hours and budget, and a portfolio's lean budget whose guardrails add up to
// it. On the demo data (PLANNIQ_E2E_DEMO=1, with rake planniq:demo_finances). The share it changes is set back.
const { test, expect } = require("@playwright/test");

test.describe.serial("Money and time", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test("Over budget: a project whose forecast passes its budget is red on Finances", async ({ page }) => {
    await page.goto("/planniq/finances");
    const line = page.locator('[data-test-selector="planniq-finance-line"]').filter({ has: page.getByRole("link", { name: "Data centre Luxembourg move", exact: true }) });
    await expect(line).toContainText("€ 400k");
    await expect(line.locator(".planniq-status--off-track")).toHaveText("Over budget");
    const ok = page.locator('[data-test-selector="planniq-finance-line"]').filter({ has: page.getByRole("link", { name: "Northwind rollout Lyon", exact: true }) });
    await expect(ok.locator(".planniq-status--on-track")).toBeVisible();
  });

  test("A project's budget shows budget, spent, forecast, SPI and CPI and its hours by work item", async ({ page }) => {
    await page.goto("/projects/data-centre-luxembourg-move/planniq/money?tab=budget");
    const tiles = page.locator('[data-test-selector="planniq-budget-tiles"]');
    await expect(tiles).toContainText("€ 400k");
    await expect(tiles).toContainText("€ 380k");
    await expect(tiles).toContainText("SPI · CPI");
    await expect(page.locator('[data-test-selector="planniq-entries"]')).toContainText("Work of Data centre Luxembourg move");
    await page.goto("/projects/data-centre-luxembourg-move/planniq/money");
    await expect(page.locator('[data-test-selector="planniq-my-hours"]')).toBeVisible();
  });

  test("Guardrails: the guardrails of Digital Schleswig-Holstein add up to its lean budget", async ({ page }) => {
    await page.goto("/projects/digital-schleswig-holstein/planniq/lean_budget?year=2026");
    const guardrails = page.locator('[data-test-selector="planniq-guardrail"]');
    await expect(guardrails).toHaveCount(3);
    for (const label of ["Digital workplace", "Citizen services", "Grid and infrastructure"]) await expect(page.locator('[data-test-selector="planniq-lean"]')).toContainText(label);
    await expect(page.locator('[data-test-selector="planniq-lean-total"]')).toHaveText("€ 1.0m");
    await expect(page.locator('[data-test-selector="planniq-guardrail-sum"]')).toHaveText("€ 1.0m");
  });

  test("A train's share of its guardrail is set on the lean budget", async ({ page }) => {
    await page.goto("/projects/digital-schleswig-holstein/planniq/lean_budget?year=2026");
    const form = page.locator('[data-test-selector="planniq-lean-form"]');
    const share = form.getByLabel("Share of Workplace solution train, %");
    const before = await share.inputValue();
    await share.fill("40");
    await form.getByRole("button", { name: "Save" }).click();
    await expect(page.locator('[data-test-selector="planniq-guardrail"]', { hasText: "Digital workplace" })).toContainText("40 %");
    await expect(page.locator('[data-test-selector="planniq-guardrail"]', { hasText: "Digital workplace" })).toContainText("€ 132k");
    await page.locator('[data-test-selector="planniq-lean-form"]').getByLabel("Share of Workplace solution train, %").fill(before);
    await page.locator('[data-test-selector="planniq-lean-form"]').getByRole("button", { name: "Save" }).click();
    await expect(page.locator('[data-test-selector="planniq-guardrail"]', { hasText: "Digital workplace" })).toContainText(`${before} %`);
  });
});
