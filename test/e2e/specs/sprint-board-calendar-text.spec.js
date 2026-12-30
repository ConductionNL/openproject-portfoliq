// The sprint board, the Meetings calendar and Text made for a widget (design-system ADR 0039, 16 November 2026), on a
// Scrum team's Overview: the board's columns as on Boards with cards of real work items; the calendar's working week
// with ‹ › between weeks and its legend; Text written in place and kept for this person on this project. The team is
// found, not named, so the spec survives a new set of demo data. Puts the page's widgets and text back after.
const { test, expect } = require("@playwright/test");

const layout = (page) => page.locator("[data-thematiq-widgets] > [data-widget-key]").evaluateAll((l) => l.map((w) => ({ key: w.dataset.widgetKey, size: w.dataset.widgetSize, ...(w.dataset.widgetTail ? { tail: w.dataset.widgetTail } : {}) })));
const put = (page, l) => page.evaluate(async (l) => {
  const g = document.querySelector("[data-thematiq-widgets]");
  await fetch(g.dataset.saveUrl, { method: "PUT", credentials: "same-origin",
    headers: { "Content-Type": "application/json", "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content, "X-Requested-With": "XMLHttpRequest" },
    body: JSON.stringify({ layout: l }) });
}, l);

// The projects whose Add widget offers the sprint widgets: the Scrum teams.
async function scrumTeams(page) {
  await page.goto("/");
  const ids = await page.evaluate(async () => {
    const r = await fetch("/api/v3/projects?pageSize=200", { credentials: "same-origin" });
    return r.ok ? (await r.json())._embedded.elements.map((p) => p.identifier) : [];
  });
  const teams = [];
  for (const id of ids) {
    const res = await page.goto(`/projects/${id}`);
    if (res.ok() && await page.locator('#project-widgets .planniq-wpick__check[value="current_sprint"]').count()) teams.push(id);
  }
  return teams;
}

let teams = [];
let team;
test.beforeAll(async ({ browser }) => {
  const page = await browser.newPage();
  teams = await scrumTeams(page);
  team = teams[0];
  await page.close();
});

test("the sprint board widget has the columns of Boards and cards of the sprint's work items", async ({ page }) => {
  test.skip(!teams.length, "no Scrum team on this instance");
  // The first team with a sprint; the others get their widgets back at once.
  let found = null;
  let before;
  for (const id of teams) {
    await page.goto(`/projects/${id}`);
    before = await layout(page);
    await put(page, [{ key: "current_sprint", size: "two_thirds" }]);
    await page.reload();
    if (await page.locator('[data-widget-key="current_sprint"] .planniq-wsb').count()) { found = id; break; }
    await put(page, before);
  }
  test.skip(!found, "no Scrum team with a sprint");
  try {
    const w = page.locator('[data-widget-key="current_sprint"]');
    const heads = w.locator(".planniq-wsb__head");
    await expect(heads.locator(".planniq-wsb__name").first()).toBeVisible();
    const names = await heads.locator(".planniq-wsb__name").allTextContents();
    // New, the working column and In review first, in that order.
    expect(["New", "In review"].every((n, i) => names.indexOf(n) === i * 2)).toBe(true);
    for (const n of ["New", "In review"]) expect(names).toContain(n);
    expect(names.filter((n) => ["In development", "In progress"].includes(n))).toHaveLength(1);
    await expect(w.locator(".planniq-wsb__dot")).toHaveCount(names.length);
    const chips = await heads.locator(".planniq-wsb__chip").allTextContents();
    chips.forEach((c) => expect(c).toMatch(/^\d+ pts? · \d+$/));
    const cards = chips.reduce((s, c) => s + Number(c.split("· ")[1]), 0);
    await expect(w.locator(".planniq-wsb__card")).toHaveCount(cards);
    await expect(w.locator(".planniq-wsb__top")).toContainText("Day");
    await expect(w.locator(".planniq-wsb__top")).toContainText("points");
    if (cards) {
      const card = w.locator(".planniq-wsb__card").first();
      await expect(card).toHaveAttribute("href", /\/work_packages\/\d+/);
      await expect(card.locator(".planniq-wsb__type")).not.toBeEmpty();
      await expect(card.locator(".planniq-wsb__title")).not.toBeEmpty();
      await expect(card.locator(".planniq-wsb__pts")).toHaveText(/^\d+ pts?$/);
    }
  } finally {
    await put(page, before);
  }
});

test("the Meetings calendar shows the working week, goes between weeks and names its colours", async ({ page }) => {
  test.skip(!team, "no Scrum team on this instance");
  await page.goto(`/projects/${team}`);
  const before = await layout(page);
  await put(page, [{ key: "meetings_calendar", size: "two_thirds" }]);
  try {
    await page.reload();
    const w = page.locator('[data-widget-key="meetings_calendar"] [data-planniq-wcal]');
    const now = w.locator(".planniq-wcal__week:not([hidden])");
    await expect(now).toHaveCount(1);
    await expect(now.locator(".planniq-wcal__day")).toHaveCount(5);
    await expect(now.locator(".planniq-wcal__hours span")).toHaveText(["9:00", "10:00", "11:00", "12:00", "13:00", "14:00", "15:00", "16:00"]);
    const weekday = [1, 2, 3, 4, 5].includes(new Date().getDay());
    await expect(now.locator(".planniq-wcal__day.is-today")).toHaveCount(weekday ? 1 : 0);
    const legend = await w.locator(".planniq-wcal__legend li").allTextContents();
    expect(legend.slice(0, 4)).toEqual(["Refinement", "Review", "Retrospective", "Planning"]);
    const span = await now.locator(".planniq-wcal__span").textContent();
    await now.locator('[data-planniq-wcal-go="1"]').click();
    const next = w.locator(".planniq-wcal__week:not([hidden])");
    await expect(next.locator(".planniq-wcal__span")).not.toHaveText(span);
    await next.locator('[data-planniq-wcal-go="-1"]').click();
    await expect(w.locator(".planniq-wcal__week:not([hidden]) .planniq-wcal__span")).toHaveText(span);
    // A meeting sits in its day between 9:00 and 17:00 and opens the meeting.
    const m = w.locator(".planniq-wcal__meeting").first();
    if (await m.count()) await expect(m).toHaveAttribute("href", /\/meetings\/\d+/);
    expect(await page.evaluate(() => getComputedStyle(document.querySelector(".planniq-wcal__step")).fontFamily)).toMatch(/Lato/);
  } finally {
    await put(page, before);
  }
});

test("Home offers the Meetings calendar", async ({ page }) => {
  await page.goto("/");
  await expect(page.locator('.planniq-home [data-wpick-group="collaborate"] .planniq-wpick__check[value="meetings_calendar"]')).toHaveCount(1);
});

test("Text is written in place and kept for this person on this project", async ({ page }) => {
  test.skip(!team, "no Scrum team on this instance");
  await page.goto(`/projects/${team}`);
  const before = await layout(page);
  await put(page, [{ key: "custom_text", size: "third" }]);
  const text = `Our agreements ${Date.now()}`;
  const clear = () => page.evaluate(async (url) => {
    await fetch(url, { method: "POST", credentials: "same-origin", headers: { "Content-Type": "application/x-www-form-urlencoded", "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content },
      body: "body=" });
  }, `/projects/${team}/overview_widgets/text`);
  try {
    await clear();
    await page.reload();
    const w = page.locator('[data-widget-key="custom_text"]');
    const view = w.locator("[data-planniq-wtext-view]");
    await expect(view).toContainText("A text of your own for everyone who opens");
    await expect(w.locator("[data-planniq-wtext-form]")).toBeHidden();
    await view.click();
    await expect(view).toBeHidden();
    const editor = w.locator(".ck-editor__editable");
    await expect(editor).toBeVisible();
    await editor.click();
    await page.keyboard.type(text);
    await w.locator('[data-test-selector="planniq-text-save"]').click();
    await page.waitForURL(new RegExp(`/projects/${team}`));
    await expect(page.locator('[data-widget-key="custom_text"] [data-planniq-wtext-view]')).toContainText(text);
    // Cancel puts the text back without saving.
    await page.locator('[data-widget-key="custom_text"] [data-planniq-wtext-view]').click();
    await page.locator('[data-widget-key="custom_text"] [data-planniq-wtext-cancel]').click();
    await expect(page.locator('[data-widget-key="custom_text"] [data-planniq-wtext-view]')).toBeVisible();
    await expect(page.locator('[data-widget-key="custom_text"]')).not.toContainText(/planniq/i);
  } finally {
    await clear();
    await put(page, before);
  }
});
