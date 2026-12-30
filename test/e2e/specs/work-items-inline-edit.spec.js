// Changing a work item in a project's Work items list (design-system ADR 0039, 16 November 2026): a click on the
// status, priority, type, assignee or due date opens a picker under it; a click on the subject makes it a text field.
// The test makes its own task in Northwind rollout Lyon and deletes it after.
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

// The row by its key's link: while the subject is a text field the row has no subject text.
const row = (page) => page.locator("tr.thematiq-list__row", { has: page.locator(`td.thematiq-list__id a[href*="/details/${made.wp.id}/"]`) });
const cell = (page, field) => row(page).locator(`.planniq-wi-val[data-wi-edit="${field}"]`);
const fresh = async (page) => (await api(page, "GET", `/api/v3/work_packages/${made.wp.id}`)).json;

test.describe.serial("Changing work items in the list", () => {
  test.beforeAll(async ({ browser }) => {
    const page = await browser.newPage({ storageState: ".auth/admin.json" });
    const project = (await api(page, "GET", "/api/v3/projects/northwind-rollout-lyon")).json;
    const types = (await api(page, "GET", `/api/v3/projects/${project.id}/types`)).json._embedded.elements;
    made.types = types;
    made.subject = `Inline ${run}`;
    const created = await api(page, "POST", `/api/v3/projects/${project.id}/work_packages`,
      { subject: made.subject, _links: { type: { href: (types.find((t) => t.name === "Task") || types[0])._links.self.href } } });
    expect(created.status, JSON.stringify(created.json)).toBe(201);
    made.wp = created.json;
    await page.close();
  });

  test.afterAll(async ({ browser }) => {
    const page = await browser.newPage({ storageState: ".auth/admin.json" });
    if (made.wp) await api(page, "DELETE", `/api/v3/work_packages/${made.wp.id}`);
    await page.close();
  });

  test.beforeEach(async ({ page }) => {
    await page.goto("/projects/northwind-rollout-lyon/work_packages?state=all");
    await expect(row(page)).toBeVisible();
  });

  test("status and priority from a picker with their options", async ({ page }) => {
    const before = await fresh(page);
    await cell(page, "status").click();
    const pop = row(page).locator(".planniq-wi-pop");
    await expect(pop.locator(".planniq-wi-pop__option").first()).toBeVisible();
    const choice = pop.locator(".planniq-wi-pop__option:not(.is-current)").first();
    const name = (await choice.textContent()).trim();
    await choice.click();
    await expect.poll(async () => (await fresh(page))._links.status.title).toBe(name);
    expect((await fresh(page))._links.status.title).not.toBe(before._links.status.title);
    await expect(row(page).locator(".planniq-status")).toHaveText(name);

    await cell(page, "priority").click();
    const prio = row(page).locator(".planniq-wi-pop .planniq-wi-pop__option:not(.is-current)").first();
    const pname = (await prio.textContent()).trim();
    await prio.click();
    await expect.poll(async () => (await fresh(page))._links.priority.title).toBe(pname);
  });

  test("the type from a picker in its colours, and the start date", async ({ page }) => {
    await cell(page, "type").click();
    const pop = row(page).locator(".planniq-wi-pop");
    await expect(pop.locator(".planniq-wi-pop__option .planniq-type").first()).toBeVisible();
    await page.screenshot({ path: ".results/inline-type-picker.png" });
    // a type with a start and a due date, not a milestone
    const choice = pop.locator(".planniq-wi-pop__option:not(.is-current)").filter({ hasNotText: /milestone|phase|gate/i }).first();
    const name = (await choice.textContent()).trim();
    await choice.click();
    await expect.poll(async () => (await fresh(page))._links.type.title).toBe(name);
    await cell(page, "start").click();
    await row(page).locator(".planniq-wi-pop__date").fill("2026-11-30");
    await row(page).locator(".planniq-wi-pop .button.-primary").click();
    await expect.poll(async () => (await fresh(page)).startDate).toBe("2026-11-30");
  });

  test("the assignee from a search over the project's people, and back to nobody", async ({ page }) => {
    await cell(page, "assignee").click();
    const pop = row(page).locator(".planniq-wi-pop");
    await expect(pop.locator(".planniq-wi-pop__search")).toBeFocused();
    const person = pop.locator(".planniq-wi-pop__option").nth(1);
    test.skip(!(await person.count()), "nobody can be assigned in this project");
    const name = (await person.textContent()).trim();
    await pop.locator(".planniq-wi-pop__search").fill(name.slice(0, 4));
    await expect(pop.locator(".planniq-wi-pop__option:visible", { hasText: name })).toBeVisible();
    await pop.locator(".planniq-wi-pop__option", { hasText: name }).first().click();
    await expect.poll(async () => (await fresh(page))._links.assignee.title).toBe(name);
    await cell(page, "assignee").click();
    await row(page).locator(".planniq-wi-pop__option").first().click();
    await expect.poll(async () => (await fresh(page))._links.assignee.href).toBeNull();
  });

  test("the due date with a date field, and No date", async ({ page }) => {
    await cell(page, "due").click();
    await row(page).locator(".planniq-wi-pop__date").fill("2026-12-18");
    await row(page).locator(".planniq-wi-pop .button.-primary").click();
    await expect.poll(async () => (await fresh(page)).dueDate).toBe("2026-12-18");
    await cell(page, "due").click();
    await row(page).locator(".planniq-wi-pop .button:not(.-primary)").click();
    await expect.poll(async () => (await fresh(page)).dueDate).toBeNull();
  });

  test("the subject in place: Escape leaves it, Enter keeps it; the key still opens the work item", async ({ page }) => {
    await row(page).locator("a.thematiq-list__title").click();
    const input = row(page).locator(".planniq-wi-subject");
    await input.fill("Not kept");
    await input.press("Escape");
    await expect(row(page).locator("a.thematiq-list__title")).toHaveText(made.subject);
    await row(page).locator("a.thematiq-list__title").click();
    made.subject = `Inline ${run} renamed`;
    await row(page).locator(".planniq-wi-subject").fill(made.subject);
    await row(page).locator(".planniq-wi-subject").press("Enter");
    await expect.poll(async () => (await fresh(page)).subject).toBe(made.subject);
    await expect(row(page).locator("a.thematiq-list__title")).toHaveText(made.subject);
    await row(page).locator("td.thematiq-list__id a").click();
    await expect(page.locator("#planniq-wi-pane")).toContainText(made.subject);
  });
});
