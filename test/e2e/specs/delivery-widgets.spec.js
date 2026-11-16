// Delivery widgets (design-system ADR 0039, 16 November 2026): Add widget has a Delivery category on a project with
// Delivery in its menu and on Home; each widget draws from what the Delivery pages read and links to Delivery in
// its head. Puts the page's widgets back after.
const { test, expect } = require("@playwright/test");

const layout = (page) => page.locator("[data-thematiq-widgets] > [data-widget-key]").evaluateAll((l) => l.map((w) => ({ key: w.dataset.widgetKey, size: w.dataset.widgetSize })));
const put = (page, l) => page.evaluate(async (l) => {
  const g = document.querySelector("[data-thematiq-widgets]");
  await fetch(g.dataset.saveUrl, { method: "PUT", credentials: "same-origin",
    headers: { "Content-Type": "application/json", "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content, "X-Requested-With": "XMLHttpRequest" },
    body: JSON.stringify({ layout: l }) });
}, l);

async function check(page, scope, keys, link) {
  const cards = await page.locator(`${scope} [data-wpick-group="delivery"] .planniq-wpick__check`).evaluateAll((l) => l.map((c) => c.value));
  expect(cards).toEqual(keys);
  const before = await layout(page);
  await put(page, keys.map((key) => ({ key, size: "half" })));
  try {
    await page.reload();
    for (const key of keys) {
      const w = page.locator(`[data-widget-key="${key}"]`);
      await expect(w).toBeVisible();
      await expect(w).not.toContainText("could not be loaded");
      await expect(w.locator(".planniq-widget__link")).toHaveAttribute("href", link);
    }
  } finally {
    await put(page, before);
  }
}

test("a Scrum team's Overview offers the five Delivery widgets, about the team", async ({ page }) => {
  const res = await page.goto("/projects/team-core");
  test.skip(!res.ok(), "no Scrum team Team Core on this instance");
  const start = await layout(page);
  await check(page, "#project-widgets", ["delivery_overview", "delivery_releases", "delivery_prs", "delivery_pipelines", "delivery_tests"], /\/projects\/team-core\/delivery/);
  await put(page, [{ key: "delivery_prs", size: "half" }, { key: "delivery_overview", size: "half" }]);
  await page.reload();
  // Team Core's repository has its pull requests, and the overview names the team.
  await expect(page.locator('[data-widget-key="delivery_overview"] .planniq-wdel__title').first()).toHaveText("Team Core");
  await expect(page.locator('[data-widget-key="delivery_prs"] .planniq-wdel__row').first()).toBeVisible();
  await put(page, start);
});

test("Home offers Delivery by team and the four others, linking to global Delivery", async ({ page }) => {
  await page.goto("/");
  await check(page, ".planniq-home", ["delivery_teams", "delivery_releases", "delivery_prs", "delivery_pipelines", "delivery_tests"], /\/delivery(\?|$)/);
});

test("the Delivery category is there exactly where the project menu has Delivery", async ({ page }) => {
  for (const id of ["digital-schleswig-holstein", "workplace-art", "northwind-rollout-lyon"]) {
    const res = await page.goto(`/projects/${id}`);
    if (!res.ok() || !(await page.locator("#project-widgets").count())) continue;
    const menu = await page.locator('#main-menu li[data-name="planniq_project_delivery"]').count();
    expect(await page.locator('#project-widgets [data-wpick-group="delivery"]').count(), id).toBe(menu ? 1 : 0);
  }
});
