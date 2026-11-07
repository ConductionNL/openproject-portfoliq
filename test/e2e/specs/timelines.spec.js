// The scenarios of the change timelines (specs op-timelines, op-ec-timelines): Projects on one scale with four tabs,
// a portfolio that folds on every tab, milestones that explain themselves, late dependencies in red and what-if
// scenarios that move dates without saving them. The test makes its own milestone, work items and relation in the
// Northwind rollout Lyon and Team Lyon, and removes them.
const { test, expect } = require("@playwright/test");

const run = Date.now().toString(36);
const made = {};

async function api(page, method, url, data) {
  const response = await page.request.fetch(url, {
    method, headers: { "X-Requested-With": "XMLHttpRequest", "Content-Type": "application/json" },
    data: data ? JSON.stringify(data) : undefined,
  });
  return { status: response.status(), json: await response.json().catch(() => null) };
}

const iso = (date) => date.toISOString().slice(0, 10);
const inDays = (n) => { const d = new Date(); d.setDate(d.getDate() + n); return iso(d); };

test.describe.serial("Timelines", () => {
  test.beforeAll(async ({ browser }) => {
    const page = await browser.newPage({ storageState: ".auth/admin.json" });
    const wp = async (project, subject, type, fields) => {
      const created = await api(page, "POST", `/api/v3/projects/${project}/work_packages`, {
        subject, ...fields, _links: { type: { href: type } },
      });
      expect(created.status, JSON.stringify(created.json)).toBe(201);
      return created.json;
    };
    const types = async (project) => (await api(page, "GET", `/api/v3/projects/${project}/types`)).json._embedded.elements;
    const demo = await types("northwind-rollout-lyon");
    const scrum = await types("team-lyon");
    const milestone = demo.find((t) => t.isMilestone) || demo[0];
    const task = (list) => (list.find((t) => !t.isMilestone && t.name === "Task") || list.find((t) => !t.isMilestone))._links.self.href;
    made.milestone = await wp("northwind-rollout-lyon", `Gate ${run}`, milestone._links.self.href, { date: inDays(20), description: { raw: `Checks the plan ${run}` } });
    made.before = await wp("northwind-rollout-lyon", `Build ${run}`, task(demo), { startDate: inDays(5), dueDate: inDays(40) });
    made.after = await wp("team-lyon", `Test ${run}`, task(scrum), { startDate: inDays(30), dueDate: inDays(50), scheduleManually: true });
    const relation = await api(page, "POST", `/api/v3/work_packages/${made.after.id}/relations`, {
      type: "follows", _links: { to: { href: `/api/v3/work_packages/${made.before.id}` } },
    });
    expect(relation.status, JSON.stringify(relation.json)).toBe(201);
    made.relation = relation.json;
    // The relation schedules the follower after its predecessor; scheduled by hand it keeps the earlier start.
    const after = (await api(page, "GET", made.after._links.self.href)).json;
    const moved = await api(page, "PATCH", made.after._links.self.href, {
      lockVersion: after.lockVersion, scheduleManually: true, startDate: inDays(30), dueDate: inDays(50),
    });
    expect(moved.status, JSON.stringify(moved.json)).toBe(200);
    await page.close();
  });

  test.afterAll(async ({ browser }) => {
    if (process.env.PLANNIQ_E2E_KEEP === "1") return;
    const page = await browser.newPage({ storageState: ".auth/admin.json" });
    if (made.relation) await api(page, "DELETE", made.relation._links.self.href);
    for (const item of [made.after, made.before, made.milestone].filter(Boolean)) await api(page, "DELETE", item._links.self.href);
    await page.evaluate(() => { try { localStorage.removeItem("planniq-timelines-folded"); } catch (e) { /* none */ } }).catch(() => {});
    await page.close();
  });

  test("Timelines lists Projects on one scale with its four tabs", async ({ page }) => {
    await page.goto("/timelines");
    await expect(page.locator('[data-test-selector="planniq-timeline-tabs"] a')).toHaveText(["Roadmap", "Gantt", "Milestones", "Capacity and scenarios"]);
    await expect(page.locator('[data-test-selector="planniq-timeline-row"]', { hasText: "Northwind rollout Lyon" })).toBeVisible();
    const height = await page.locator('[data-test-selector="planniq-timeline-row"]').first().evaluate((el) => el.getBoundingClientRect().height);
    expect(Math.round(height)).toBe(36);
  });

  test("A milestone explains itself on focus", async ({ page }) => {
    await page.goto("/timelines?tab=gantt");
    const milestone = page.locator('[data-test-selector="planniq-milestone"]', { hasText: `Gate ${run}` });
    await milestone.focus();
    const tip = milestone.locator(".planniq-timeline__tip");
    await expect(tip).toBeVisible();
    await expect(tip).toContainText("Northwind rollout Lyon");
    await expect(tip).toContainText(`Checks the plan ${run}`);
  });

  test("A late dependency between projects is red", async ({ page }) => {
    await page.goto("/timelines?tab=gantt");
    const item = page.locator('[data-test-selector="planniq-dependencies"] li', { hasText: `Test ${run}` });
    await expect(item).toContainText(`Build ${run}`);
    await expect(item).toContainText("Late");
    await expect(page.locator(".planniq-timeline__arrow--late").first()).toBeAttached();
  });

  test("Fold a portfolio: its rows hide on every tab", async ({ page }) => {
    await page.goto("/timelines?tab=gantt");
    const fold = page.locator("[data-fold]").first();
    const key = await fold.getAttribute("data-fold");
    await fold.click();
    await expect(fold).toHaveAttribute("aria-expanded", "false");
    await expect(page.locator(`.planniq-timeline__row[data-group="${key}"]`).first()).toBeHidden();
    for (const tab of ["roadmap", "capacity"]) {
      await page.goto(`/timelines?tab=${tab}`);
      const rows = page.locator(`.planniq-timeline__row[data-group="${key}"]`);
      if (await rows.count()) await expect(rows.first()).toBeHidden();
    }
    await page.goto("/timelines?tab=gantt");
    await page.locator(`[data-fold="${key}"]`).click();
    await expect(page.locator(`.planniq-timeline__row[data-group="${key}"]`).first()).toBeVisible();
  });

  test("A what-if scenario moves a milestone without saving it", async ({ page }) => {
    await page.goto("/timelines?tab=capacity");
    const form = page.locator('[data-test-selector="planniq-scenarios"]');
    await form.locator("#scenario-name").fill(`Later ${run}`);
    await form.locator("#scenario-project").selectOption({ label: "Northwind rollout Lyon" });
    await form.locator("#scenario-days").fill("14");
    await form.getByRole("button", { name: "Move" }).click();
    await expect(page.locator('[data-test-selector="planniq-scenario-on"]')).toContainText(`Later ${run}`);
    const url = new URL(page.url());
    await page.goto(`/timelines?tab=milestones&scenario=${url.searchParams.get("scenario")}`);
    await expect(page.locator('[data-test-selector="planniq-milestone-list"] tr', { hasText: `Gate ${run}` })).toContainText("was");
    const saved = await api(page, "GET", made.milestone._links.self.href);
    expect(saved.json.date).toBe(made.milestone.date);
    await page.goto("/timelines?tab=capacity");
    await page.locator('[data-test-selector="planniq-scenarios"] li', { hasText: `Later ${run}` }).getByRole("button", { name: "Delete" }).click();
    await expect(page.locator('[data-test-selector="planniq-scenarios"] li', { hasText: `Later ${run}` })).toHaveCount(0);
  });
});
