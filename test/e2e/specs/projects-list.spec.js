// The scenarios of the change projects-list (spec op-projects-list): the twin's Projects list in the running
// OpenProject, grouped by portfolio with each level one step in, rows computed from OpenProject's data, the filter,
// the CSV export and New project as a dialog. The tests make their own train, team and project under the portfolio
// PLANNIQ_E2E_PORTFOLIO (creating a portfolio needs an Enterprise token).
const { test, expect } = require("@playwright/test");

const run = Date.now().toString(36);
const portfolioName = process.env.PLANNIQ_E2E_PORTFOLIO;
const made = {};

async function api(page, method, url, data) {
  const response = await page.request.fetch(url, {
    method, headers: { "X-Requested-With": "XMLHttpRequest", "Content-Type": "application/json" },
    data: data ? JSON.stringify(data) : undefined,
  });
  return { status: response.status(), json: await response.json().catch(() => null) };
}

// The project schema's custom fields by name: { "Portfolio level": { key: "customField3", options: { "Release train": href } } }.
async function fields(page) {
  // The form's schema embeds the allowed values of list fields; the plain schema does not.
  const { json: form } = await api(page, "POST", "/api/v3/projects/form", {});
  const json = form._embedded.schema;
  const out = {};
  for (const [key, field] of Object.entries(json)) {
    if (!key.startsWith("customField")) continue;
    const options = {};
    (field._embedded?.allowedValues || []).forEach((value) => { options[value.value || value.name] = value._links.self.href; });
    out[field.name] = { key, options };
  }
  return out;
}

async function project(page, schema, { name, parent, level, way, lead, status }) {
  const links = { parent: { href: parent } };
  if (level) links[schema["Portfolio level"].key] = { href: schema["Portfolio level"].options[level] };
  if (way) links[schema["Way of working"].key] = { href: schema["Way of working"].options[way] };
  if (lead) links[schema.Lead.key] = { href: lead };
  const created = await api(page, "POST", "/api/v3/projects", {
    name, identifier: `${name}-${run}`.toLowerCase().replace(/[^a-z0-9-]+/g, "-"), _links: links,
    ...(status ? { statusExplanation: { raw: "Waiting for the supplier" } } : {}),
  });
  expect(created.status, JSON.stringify(created.json)).toBe(201);
  if (status) await api(page, "PATCH", `/api/v3/projects/${created.json.id}`, { _links: { status: { href: `/api/v3/project_statuses/${status}` } } });
  return created.json;
}

test.describe.serial("Projects", () => {
  test.skip(!portfolioName, "set PLANNIQ_E2E_PORTFOLIO to an existing portfolio");

  test.beforeAll(async ({ browser }) => {
    const page = await browser.newPage({ storageState: ".auth/admin.json" });
    const schema = await fields(page);
    const portfolios = await api(page, "GET", `/api/v3/workspaces?filters=${encodeURIComponent(JSON.stringify([{ name_and_identifier: { operator: "~", values: [portfolioName] } }]))}`);
    const portfolio = (portfolios.json?._embedded?.elements || []).find((p) => p.name === portfolioName);
    const parent = portfolio ? portfolio._links.self.href : null;
    const me = (await api(page, "GET", "/api/v3/users/me")).json;
    made.train = await project(page, schema, { name: `Train ${run}`, parent, level: "Release train", way: "Agile release train", lead: me._links.self.href });
    made.team = await project(page, schema, { name: `Team ${run}`, parent: made.train._links.self.href, level: "Scrum team", way: "Scrum" });
    made.risky = await project(page, schema, { name: `Risky ${run}`, parent, level: "Project", way: "Waterfall", status: "at_risk" });
    await page.close();
  });

  test("Open Projects: projects under their portfolio, a team one step in under its train", async ({ page }) => {
    await page.goto("/projects");
    const list = page.locator("#planniq-projects-list");
    await expect(list.locator(".thematiq-list__group", { hasText: portfolioName })).toBeVisible();
    const train = list.locator("tr.thematiq-list__row", { hasText: `Train ${run}` });
    const team = list.locator("tr.thematiq-list__row", { hasText: `Team ${run}` });
    await expect(team).toHaveAttribute("data-level", String(Number(await train.getAttribute("data-level")) + 1));
    await expect(train).toContainText("Release train");
    await expect(train.locator(".planniq-lead")).toBeVisible();
  });

  test("A Scrum team: label Scrum team, way Scrum, finish Long-lived", async ({ page }) => {
    await page.goto("/projects");
    const team = page.locator("#planniq-projects-list tr.thematiq-list__row", { hasText: `Team ${run}` });
    await expect(team).toContainText("Scrum team");
    await expect(team.locator(".planniq-way")).toHaveText("Scrum");
    await expect(team).toContainText("Long-lived");
  });

  test("the filter keeps only projects at risk; Clear all brings the rest back", async ({ page }) => {
    await page.goto("/projects");
    const panel = page.locator("#planniq-projects-filter-panel");
    await page.locator(".thematiq-filter__button").click();
    for (const status of await panel.locator('fieldset[data-facet="status"] input').evaluateAll((inputs) => inputs.map((i) => i.dataset.value))) {
      if (status !== "At risk") await panel.locator('fieldset[data-facet="status"] label', { hasText: status }).click();
    }
    await panel.locator(".thematiq-filter__done").click();
    await expect(page.locator("tr.thematiq-list__row", { hasText: `Risky ${run}` })).toBeVisible();
    await expect(page.locator("tr.thematiq-list__row", { hasText: `Team ${run}` })).toBeHidden();
    await page.locator(".thematiq-filter__button").click();
    await panel.locator(".thematiq-filter__clear").click();
    await expect(page.locator("tr.thematiq-list__row", { hasText: `Team ${run}` })).toBeVisible();
  });

  test("Export still works: a CSV with the list's columns", async ({ page }) => {
    const response = await page.request.get("/planniq/projects/export.csv");
    expect(response.status()).toBe(200);
    const text = await response.text();
    expect(text.split("\n")[0]).toContain("Way of working");
    expect(text).toContain(`Team ${run}`);
  });

  test("From the plus menu: Projects opens with the New project dialog", async ({ page }) => {
    await page.goto("/");
    await page.locator("#op-app-header--quick-add-menu-button").click();
    await page.locator("#op-app-header--quick-add-menu-list [role=menuitem]").filter({ hasText: "Project" }).click();
    await expect(page).toHaveURL(/\/projects\?new=1/);
    await expect(page.locator("#planniq-new-project-dialog")).toBeVisible();
    await page.locator("#planniq-new-project-dialog [data-planniq-close]").first().click();
    await expect(page.locator("#planniq-new-project-dialog")).toBeHidden();
  });

  test("New project on Projects opens the dialog, and Continue reaches OpenProject's wizard", async ({ page }) => {
    await page.goto("/projects");
    await page.locator('[data-test-selector="planniq-new-project-button"]').click();
    const dialog = page.locator("#planniq-new-project-dialog");
    await expect(dialog).toBeVisible();
    await dialog.locator("[data-planniq-submit]").click();
    await expect(page).toHaveURL(/\/projects\/new\?.*planniq=1/);
  });

  test("OpenProject's own list stays reachable", async ({ page }) => {
    await page.goto("/projects?filters=[]");
    await expect(page.locator('[data-test-selector="planniq-projects"]')).toHaveCount(0);
  });
});
