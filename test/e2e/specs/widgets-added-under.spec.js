// A widget added from Add widget goes under all the others, at the left, on Home and on a project's Overview
// (design-system ADR 0039, 16 November 2026). It keeps that place after a reload. Each test puts the page back.
const { test, expect } = require("@playwright/test");

const grid = '[data-thematiq-widgets]';
const layoutOf = (page) => page.locator(`${grid} > [data-widget-key]`).evaluateAll((list) => list.map((w) => {
  const r = w.getBoundingClientRect();
  const g = w.parentElement.getBoundingClientRect();
  return { key: w.dataset.widgetKey, size: w.dataset.widgetSize, tail: w.dataset.widgetTail, top: r.top, bottom: r.bottom, left: r.left - g.left };
}));

// Puts a saved layout back through the grid's own save url.
async function putBack(page, before) {
  await page.evaluate(async (layout) => {
    const g = document.querySelector('[data-thematiq-widgets]');
    const token = document.querySelector('meta[name="csrf-token"]').content;
    await fetch(g.dataset.saveUrl, { method: 'PUT', credentials: 'same-origin',
      headers: { 'Content-Type': 'application/json', 'X-CSRF-Token': token, 'X-Requested-With': 'XMLHttpRequest' },
      body: JSON.stringify({ layout: layout.map(({ key, size }) => ({ key, size })) }) });
  }, before);
}

async function expectUnder(page, key) {
  await expect.poll(async () => (await layoutOf(page)).map((w) => w.key).pop()).toBe(key);
  const after = await layoutOf(page);
  const added = after[after.length - 1];
  expect(added.key).toBe(key);
  expect(added.tail).toBeTruthy();
  expect(added.left).toBeLessThan(2);
  const others = after.slice(0, -1);
  if (others.length) expect(added.top).toBeGreaterThanOrEqual(Math.max(...others.map((w) => w.bottom)));
}

test.describe.serial("A widget from Add widget goes under the others", () => {
  // The picker toggles: a card ticked is a widget on the page. Take the first widget off, then put it back.
  async function offAndOn(page, scope) {
    const before = await layoutOf(page);
    const key = before[0].key;
    const pick = async (on) => {
      await page.locator(`${scope} [data-wpick-open]`).click();
      const box = page.locator(`${scope} .planniq-wpick__check[value="${key}"]`);
      if (on) await box.check({ force: true }); else await box.uncheck({ force: true });
      await page.locator(`${scope} [data-wpick-done]`).click();
    };
    await pick(false);
    await expect.poll(async () => (await layoutOf(page)).map((w) => w.key)).not.toContain(key);
    await pick(true);
    await expectUnder(page, key);
    await page.reload();
    await expectUnder(page, key);
    await putBack(page, before);
  }

  test("on Home", async ({ page }) => {
    await page.goto("/");
    // A widget comes off only through Add widget: no remove button in any head (16 November 2026).
    await expect(page.locator('[data-thematiq-widgets] [data-widget-action="remove"]')).toHaveCount(0);
    await offAndOn(page, ".planniq-home");
  });

  test("on a project's Overview", async ({ page }) => {
    const res = await page.request.get("/api/v3/projects?pageSize=50");
    const projects = (await res.json())._embedded.elements;
    let found = null;
    for (const p of projects) {
      await page.goto(`/projects/${p.identifier}`);
      if (await page.locator("#project-widgets [data-wpick-open]").count()) { found = p; break; }
    }
    expect(found, "a project with widgets").toBeTruthy();
    await expect(page.locator('#project-widgets [data-widget-action="remove"]')).toHaveCount(0);
    await offAndOn(page, "#project-widgets");
  });
});
