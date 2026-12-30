// The scenarios of the change meetings-wiki-news (specs op-global-meetings, op-global-wiki): global Meetings with a
// month calendar, Upcoming with Join and Past with Share minutes; minutes as a wiki page with the actions as work
// items; the global Wiki and News pages. The test makes its own meetings in Northwind rollout Lyon and removes them; the
// minutes page and the action work items carry "e2e" and are removed by the e2e cleanup.
const { test, expect } = require("@playwright/test");

const run = Date.now().toString(36);
const made = [];

async function api(page, method, url, data) {
  const response = await page.request.fetch(url, {
    method, headers: { "X-Requested-With": "XMLHttpRequest", "Content-Type": "application/json" },
    data: data ? JSON.stringify(data) : undefined,
  });
  return { status: response.status(), json: await response.json().catch(() => null) };
}

async function meeting(page, title, start, minutes = 60) {
  const created = await api(page, "POST", "/api/v3/meetings", {
    title, startTime: start.toISOString(), duration: `PT${minutes}M`, _links: { project: { href: "/api/v3/projects/northwind-rollout-lyon" } },
  });
  expect(created.status, JSON.stringify(created.json)).toBe(201);
  made.push(created.json.id);
  return created.json;
}

test.describe.serial("Meetings, wiki and news", () => {
  test.afterAll(async ({ browser }) => {
    const page = await browser.newPage({ storageState: ".auth/admin.json" });
    for (const id of made) await api(page, "DELETE", `/api/v3/meetings/${id}`);
    await page.close();
  });

  test("Join a meeting that starts within 10 minutes; Open one that starts later", async ({ page }) => {
    await meeting(page, `Stand-up e2e ${run}`, new Date(Date.now() + 5 * 60 * 1000), 15);
    await meeting(page, `Planning e2e ${run}`, new Date(Date.now() + 26 * 3600 * 1000));
    await page.goto("/meetings");
    await expect(page.getByRole("link", { name: "Calendar" })).toBeVisible();
    const soon = page.locator('[data-test-selector="planniq-upcoming-meeting"]', { hasText: `Stand-up e2e ${run}` });
    await expect(soon.getByRole("link", { name: "Join" })).toBeVisible();
    const later = page.locator('[data-test-selector="planniq-upcoming-meeting"]', { hasText: `Planning e2e ${run}` });
    await expect(later.getByRole("link", { name: "Open" })).toBeVisible();
  });

  test("Share minutes: a wiki page holds the minutes and two actions become work items", async ({ page }) => {
    const m = await meeting(page, `Review e2e ${run}`, new Date(Date.now() - 2 * 3600 * 1000));
    const item = await api(page, "POST", "/api/v3/meeting_agenda_items", {
      title: "Single sign-on", notes: { raw: "The realm is ready." }, _links: { meeting: { href: `/api/v3/meetings/${m.id}` } },
    });
    expect(item.status).toBe(201);
    // OpenProject takes outcomes while a meeting is in progress.
    const current = (await api(page, "GET", `/api/v3/meetings/${m.id}`)).json;
    const started = await api(page, "PATCH", `/api/v3/meetings/${m.id}`, { lockVersion: current.lockVersion, state: "in_progress" });
    expect(started.status, JSON.stringify(started.json)).toBe(200);
    for (const notes of [`Action: Tom sends the settings (e2e ${run})`, `Action: Olivia books the review (e2e ${run})`, "We use Keycloak for all districts"]) {
      const outcome = await api(page, "POST", "/api/v3/meeting_outcomes", {
        notes: { raw: notes }, kind: notes.startsWith("Action") ? "information" : "decision",
        _links: { agendaItem: { href: `/api/v3/meeting_agenda_items/${item.json.id}` } },
      });
      expect(outcome.status, JSON.stringify(outcome.json)).toBe(201);
    }
    await page.goto("/meetings");
    await page.locator('[data-test-selector="planniq-past-meeting"]', { hasText: `Review e2e ${run}` }).getByRole("button", { name: "Share minutes" }).click();
    await expect(page.getByText("2 actions are work items now").first()).toBeVisible();
    await expect(page.locator("main, #content").first()).toContainText("Single sign-on");
    await expect(page.locator("main, #content").first()).toContainText("Keycloak for all districts");

    const filters = encodeURIComponent(JSON.stringify([{ subject: { operator: "~", values: [`e2e ${run}`] } }]));
    const found = await api(page, "GET", `/api/v3/projects/northwind-rollout-lyon/work_packages?filters=${filters}`);
    expect(found.json.total).toBe(2);
    await page.goto("/meetings");
    await page.goto("/meetings?tab=past");
    await expect(page.locator('[data-test-selector="planniq-past-meeting"]', { hasText: `Review e2e ${run}` }).getByRole("link", { name: "Minutes" })).toBeVisible();
    await page.goto("/meetings?tab=calendar");
    await expect(page.locator('[data-test-selector="planniq-meeting-month"]')).toBeVisible();
  });

  test("Wiki shows a card per project, News every item with a project filter", async ({ page }) => {
    await page.goto("/wiki");
    await expect(page.locator('[data-test-selector="planniq-wiki-card"]').first()).toBeVisible();
    await page.goto("/wiki?tab=recent");
    await expect(page.locator('[data-test-selector="planniq-wiki-recent"] li').first()).toBeVisible();
    await page.goto("/news");
    const items = page.locator('[data-test-selector="planniq-news-item"]');
    await expect(items.first()).toBeVisible();
    // A project from the side card (OpNews), then a kind from the pills.
    const side = page.locator('[data-test-selector="planniq-news-projects"]').getByRole("link").first();
    const name = (await side.textContent()).replace(/\d+\s*$/, "").trim();
    await side.click();
    await expect(page).toHaveURL(/project/);
    for (const text of await items.allTextContents()) expect(text).toContain(name);
    await page.goto("/news");
    await page.locator('[data-test-selector="planniq-news-filter"]').getByRole("link", { name: /^Trains/ }).click();
    await expect(page).toHaveURL(/group=trains/);
    for (const text of await items.allTextContents()) expect(text).toMatch(/Release train|Solution train/);
  });
});
