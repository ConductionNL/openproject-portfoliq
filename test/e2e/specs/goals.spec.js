// The scenarios of the change goals (spec op-goals): goals as cards with a ring computed from their key results,
// a key result that reaches its target, and an owner's check-in that shows on the card. On the demo data
// (PLANNIQ_E2E_DEMO=1, with rake planniq:demo_goals). The key result is set back; the check-in is marked "e2e".
const { test, expect } = require("@playwright/test");

const run = Date.now().toString(36);

test.describe.serial("Goals", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  const card = (page, subject) => page.locator('[data-test-selector="planniq-goal-card"]').filter({ has: page.getByRole("link", { name: subject, exact: true }) });

  test("Goals show every goal as a card with a ring from its key results", async ({ page }) => {
    await page.goto("/planniq/goals");
    await expect(page.locator('[data-test-selector="planniq-goal-card"]')).toHaveCount(6);
    const goal = card(page, "Digital sovereignty");
    await expect(goal.locator(".planniq-ring__text")).toHaveText("81 %");
    await expect(goal.locator('[data-test-selector="planniq-key-result"]').first()).toContainText("1,240 of 2,000");
    await expect(goal).toContainText("On track");
    await expect(goal.locator('[data-test-selector="planniq-latest-check-in"]')).toBeVisible();
    for (const tab of ["key_results", "leads", "check_ins"]) {
      await page.goto(`/planniq/goals?tab=${tab}`);
      await expect(page.locator('[data-test-selector="planniq-goals"]')).toContainText("Digital sovereignty");
    }
  });

  test("Update a key result: at its target it shows 100 % and the goal's ring rises", async ({ page }) => {
    await page.goto("/planniq/goals");
    await card(page, "Digital sovereignty").getByRole("link", { name: "Digital sovereignty", exact: true }).click();
    const kr = page.locator('[data-test-selector="planniq-key-result"]', { hasText: "2,000 civil servants" });
    await kr.locator('input[name="current"]').fill("2000");
    await kr.getByRole("button", { name: "Save" }).click();
    await expect(page.locator('[data-test-selector="planniq-key-result"]', { hasText: "2,000 civil servants" }).locator('[data-test-selector="planniq-kr-value"]'))
      .toContainText("2,000 of 2,000 · 100 %");
    await expect(page.locator(".planniq-goal-page .planniq-ring__text").first()).toHaveText("100 %");

    const back = page.locator('[data-test-selector="planniq-key-result"]', { hasText: "2,000 civil servants" });
    await back.locator('input[name="current"]').fill("1240");
    await back.getByRole("button", { name: "Save" }).click();
    await expect(page.locator(".planniq-goal-page .planniq-ring__text").first()).toHaveText("81 %");
  });

  test("Owners check in: the latest check-in shows on the card", async ({ page }) => {
    await page.goto("/planniq/goals");
    await card(page, "Every project lead trained").getByRole("link", { name: "Every project lead trained", exact: true }).click();
    const form = page.locator('[data-test-selector="planniq-goal-check-in"]');
    await form.getByLabel("Off track").check();
    await form.locator("#check-in-text").fill(`Two more leads dropped out (e2e ${run})`);
    await form.getByRole("button", { name: "Check in" }).click();
    await expect(page.getByText("Your check-in shows on the goal's card.").first()).toBeVisible();
    await page.goto("/planniq/goals");
    const goal = card(page, "Every project lead trained");
    await expect(goal.locator('[data-test-selector="planniq-latest-check-in"]')).toContainText(`e2e ${run}`);
    await expect(goal).toContainText("Off track");
  });
});
