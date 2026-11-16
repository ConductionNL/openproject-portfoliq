// Burndown, Velocity and Next meetings made for a widget (design-system ADR 0039, 16 November 2026): the charts keep a
// height of 150 px whatever the card, with a legend; meetings are compact rows. Puts the page's widgets back after.
const { test, expect } = require("@playwright/test");

const layout = (page) => page.locator("[data-thematiq-widgets] > [data-widget-key]").evaluateAll((l) => l.map((w) => ({ key: w.dataset.widgetKey, size: w.dataset.widgetSize })));
const put = (page, l) => page.evaluate(async (l) => {
  const g = document.querySelector("[data-thematiq-widgets]");
  await fetch(g.dataset.saveUrl, { method: "PUT", credentials: "same-origin",
    headers: { "Content-Type": "application/json", "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content, "X-Requested-With": "XMLHttpRequest" },
    body: JSON.stringify({ layout: l }) });
}, l);

test("a Scrum team's Burndown and Velocity are 150 px high at any size, and meetings are compact rows", async ({ page }) => {
  const res = await page.goto("/projects/team-core");
  test.skip(!res.ok(), "no Scrum team Team Core on this instance");
  const before = await layout(page);
  await put(page, [{ key: "burndown", size: "third" }, { key: "velocity", size: "full" }, { key: "meetings", size: "third" }]);
  try {
    await page.reload();
    const zoom = await page.evaluate(() => parseFloat(getComputedStyle(document.documentElement).zoom) || 1);
    for (const [key, chart] of [["burndown", ".planniq-wchart"], ["velocity", ".planniq-wvel"]]) {
      const w = page.locator(`[data-widget-key="${key}"]`);
      if (await w.locator(".planniq-card__empty").count()) continue;
      const h = await w.locator(chart).evaluate((el) => el.getBoundingClientRect().height);
      expect(Math.round(h / zoom)).toBe(150);
      await expect(w.locator(".planniq-wchart__legend")).toBeVisible();
    }
    await expect(page.locator('[data-widget-key="burndown"] .planniq-wchart__pill, [data-widget-key="burndown"] .planniq-card__empty').first()).toBeVisible();
    await expect(page.locator('[data-widget-key="meetings"] .planniq-wmeet, [data-widget-key="meetings"] .planniq-card__empty').first()).toBeVisible();
    await expect(page.locator(".planniq-widget__note")).toHaveCount(0);
  } finally {
    await put(page, before);
  }
});
