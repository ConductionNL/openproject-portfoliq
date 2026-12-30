// The scenarios of the change work-items (specs op-global-work-items, op-project-work-items): the twin's Work items
// list in the running OpenProject, grouped by project with children one step in, views as pills, the filter in
// place of tabs, a row that opens beside OpenProject's list, and OpenProject's own table one click away. The tests
// make an epic, a feature under it and an overdue task in Northwind rollout Lyon, which has those types.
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

// Two different types the project has: Epic when it can, and another for the child.
async function types(page, project) {
  const { json } = await api(page, "GET", `/api/v3/projects/${project}/types`);
  const all = json._embedded.elements;
  const parent = all.find((t) => t.name === "Epic") || all[0];
  const child = all.find((t) => t.id !== parent.id);
  return { parent, child };
}

test.describe.serial("Work items", () => {
  test.beforeAll(async ({ browser }) => {
    const page = await browser.newPage({ storageState: ".auth/admin.json" });
    const project = await api(page, "GET", "/api/v3/projects/northwind-rollout-lyon");
    expect(project.status).toBe(200);
    made.project = project.json;
    const me = (await api(page, "GET", "/api/v3/users/me")).json;
    made.types = await types(page, project.json.id);
    const wp = async (subject, kind, extra = {}) => {
      const created = await api(page, "POST", `/api/v3/projects/${project.json.id}/work_packages`, {
        subject, _links: { type: { href: made.types[kind]._links.self.href }, ...(extra.links || {}) }, ...(extra.fields || {}),
      });
      expect(created.status, JSON.stringify(created.json)).toBe(201);
      return created.json;
    };
    made.epic = await wp(`Epic ${run}`, "parent");
    made.feature = await wp(`Feature ${run}`, "child", { links: { parent: { href: made.epic._links.self.href } } });
    made.overdue = await wp(`Late ${run}`, "child", { fields: { dueDate: "2020-01-31" }, links: { assignee: { href: me._links.self.href } } });
    await page.close();
  });

  // Northwind rollout Lyon is shared with thematiq's suite, whose list must not fill up with these.
  test.afterAll(async ({ browser }) => {
    const page = await browser.newPage({ storageState: ".auth/admin.json" });
    for (const item of [made.feature, made.overdue, made.epic].filter(Boolean)) await api(page, "DELETE", item._links.self.href);
    await page.close();
  });

  test("Open Work items: grouped by project, a feature one step in under its epic", async ({ page }) => {
    await page.goto("/work_packages");
    const list = page.locator("#planniq-work-items-list");
    await expect(list.locator(".thematiq-list__group", { hasText: "Northwind rollout Lyon" })).toBeVisible();
    const epic = list.locator("tr.thematiq-list__row", { hasText: `Epic ${run}` });
    const feature = list.locator("tr.thematiq-list__row", { hasText: `Feature ${run}` });
    await expect(feature).toHaveAttribute("data-level", String(Number(await epic.getAttribute("data-level")) + 1));
    for (const header of ["ID", "Subject", "Type", "Status", "Assignee", "Priority", "Due date"]) {
      await expect(list.getByRole("columnheader", { name: header })).toBeVisible();
    }
  });

  test("Overdue: the pill keeps only work items past their due date", async ({ page }) => {
    await page.goto("/work_packages");
    await page.locator(".thematiq-views__pill", { hasText: "Overdue" }).click();
    await expect(page).toHaveURL(/view=overdue/);
    await expect(page.locator("tr.thematiq-list__row", { hasText: `Late ${run}` })).toBeVisible();
    await expect(page.locator("tr.thematiq-list__row", { hasText: `Epic ${run}` })).toHaveCount(0);
    await expect(page.locator('.thematiq-views__pill[aria-current="page"]')).toContainText("Overdue");
  });

  test("the filter on type replaces tabs", async ({ page }) => {
    await page.goto("/work_packages");
    const panel = page.locator("#planniq-work-items-filter-panel");
    await page.locator(".thematiq-filter__button").click();
    // Keep only the epic's type: switch off every other value, each box found by its exact value.
    const inputs = panel.locator('fieldset[data-facet="type"] input');
    for (const value of await inputs.evaluateAll((all) => all.map((i) => i.dataset.value))) {
      if (value !== made.types.parent.name) await panel.locator(`fieldset[data-facet="type"] input[data-value="${value}"]`).click({ force: true });
    }
    await panel.locator(".thematiq-filter__done").click();
    await expect(page.locator("tr.thematiq-list__row", { hasText: `Epic ${run}` })).toBeVisible();
    await expect(page.locator("tr.thematiq-list__row", { hasText: `Feature ${run}` })).toBeHidden();
  });

  test("a row opens beside OpenProject's list, and its own table stays reachable", async ({ page }) => {
    await page.goto("/work_packages");
    // The key opens it; a click on the subject changes the subject in place (16 November 2026, ADR 0039).
    await page.locator("tr.thematiq-list__row", { hasText: `Epic ${run}` }).locator("td.thematiq-list__id a").click();
    await expect(page).toHaveURL(new RegExp(`/work_packages/details/${made.epic.id}/overview`));
    await expect(page.locator('[data-test-selector="planniq-work-items"]')).toHaveCount(0);
    await page.goto("/projects/northwind-rollout-lyon/work_packages");
    await expect(page.locator('[data-test-selector="planniq-work-items"]')).toHaveCount(0);
  });

  test("Export gives the list's columns as CSV", async ({ page }) => {
    const response = await page.request.get("/work_items/export.csv?view=overdue");
    expect(response.status()).toBe(200);
    const text = await response.text();
    expect(text.split("\n")[0]).toContain("Due date");
    expect(text).toContain(`Late ${run}`);
  });
});
