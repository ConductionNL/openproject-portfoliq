// Dependency lines on Boards start and end on their own cards (design-system ADR 0039, 16 November 2026): measured
// in the board's own pixels at the page's 90 %, and cards in the same column joined through the gap beside it.
const { test, expect } = require("@playwright/test");

test("every dependency line on Boards starts and ends on its cards", async ({ page }) => {
  await page.goto("/boards?deps=1");
  await page.waitForTimeout(800);
  const lines = await page.evaluate(() => {
    const board = document.querySelector("[data-planniq-board][data-deps]");
    if (!board) return null;
    const pairs = JSON.parse(board.dataset.deps);
    const paths = [...board.querySelectorAll(".planniq-dep-lines > path")];
    const near = (pt, r) => pt.y >= r.top - 2 && pt.y <= r.bottom + 2 && Math.min(Math.abs(pt.x - r.left), Math.abs(pt.x - r.right)) < 4;
    const out = [];
    pairs.forEach((p) => {
      const waiting = board.querySelector(`[data-wp-id="${p[0]}"]`), delivering = board.querySelector(`[data-wp-id="${p[1]}"]`);
      if (!waiting || !delivering || !waiting.offsetParent || !delivering.offsetParent) return;
      const path = paths[out.length];
      const ctm = path.getScreenCTM(), end = path.getPointAtLength(path.getTotalLength()), start = path.getPointAtLength(0);
      out.push({ pair: p.slice(0, 2).join(">"),
        ok: near(new DOMPoint(start.x, start.y).matrixTransform(ctm), delivering.getBoundingClientRect()) &&
            near(new DOMPoint(end.x, end.y).matrixTransform(ctm), waiting.getBoundingClientRect()) });
    });
    return out;
  });
  test.skip(!lines || lines.length === 0, "no dependencies on Boards");
  expect(lines.filter((l) => !l.ok).map((l) => l.pair)).toEqual([]);
});

test("the dot to draw a dependency sits on the right edge of the card under the pointer", async ({ page }) => {
  await page.goto("/boards?deps=1");
  const card = page.locator("[data-planniq-board][data-deps] [data-wp-id]").first();
  test.skip(!(await card.count()), "no cards on Boards");
  await card.hover();
  const at = await page.evaluate(() => {
    const c = document.querySelector("[data-planniq-board][data-deps] [data-wp-id]").getBoundingClientRect();
    const h = document.querySelector(".planniq-dep-handle").getBoundingClientRect();
    return { dx: Math.abs(h.left + h.width / 2 - c.right), dy: Math.abs(h.top + h.height / 2 - (c.top + c.height / 2)) };
  });
  expect(at.dx).toBeLessThan(8);
  expect(at.dy).toBeLessThan(8);
});
