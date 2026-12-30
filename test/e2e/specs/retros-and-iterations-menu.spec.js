// Retrospectives under Track for a Scrum team and Iterations under Work for a release train (design-system ADR 0039,
// 16 November 2026): each opens its tab and is the menu's current item there.
const { test, expect } = require("@playwright/test");

const items = (page) => page.locator("#main-menu .menu_root > li[data-name]").evaluateAll((l) => l.map((li) => li.dataset.name));
const current = (page) => page.locator("#main-menu .menu_root > li[data-name]:has(a.selected)").getAttribute("data-name");

test("a Scrum team has Retrospectives after Meetings, opening the Retrospectives tab of Sprints", async ({ page }) => {
  const res = await page.goto("/projects/team-core/backlogs/sprints");
  test.skip(!res.ok(), "no Scrum team Team Core on this instance");
  const list = await items(page);
  expect(list.indexOf("planniq_retros")).toBe(list.indexOf("meetings") + 1);
  expect(await current(page)).toBe("all_sprints");
  await page.locator('#main-menu li[data-name="planniq_retros"] a').first().click();
  await expect(page).toHaveURL(/tab=retros/);
  await expect(page.locator('[data-test-selector="planniq-sprint-tabs"] [aria-current="page"]')).toContainText("Retrospectives");
  expect(await current(page)).toBe("planniq_retros");
});

test("a release train has Iterations after Backlogs, opening its Team cadence", async ({ page }) => {
  const res = await page.goto("/projects/workplace-art/pi");
  test.skip(!res.ok(), "no release train Workplace ART on this instance");
  const list = await items(page);
  expect(list.indexOf("planniq_iterations")).toBe(list.indexOf("backlogs") + 1);
  expect(await current(page)).toBe("planniq_pi");
  await page.locator('#main-menu li[data-name="planniq_iterations"] a').first().click();
  await expect(page).toHaveURL(/tab=cadence/);
  await expect(page.locator('[data-test-selector="planniq-train-cadence"]')).toBeVisible();
  expect(await current(page)).toBe("planniq_iterations");
});

test("a Scrum team has no Iterations and a release train no Retrospectives", async ({ page }) => {
  await page.goto("/projects/team-core");
  expect(await items(page)).not.toContain("planniq_iterations");
  await page.goto("/projects/workplace-art");
  expect(await items(page)).not.toContain("planniq_retros");
});
