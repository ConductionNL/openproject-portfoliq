// The scenarios of the change portfolio-levels-and-hierarchy (spec op-create-project), through planniq's New project
// page and OpenProject's own wizard. The tests build their own tree, so a fresh instance works: a portfolio, a program
// and a release train under it, a Scrum team under the train.
//
// Portfolios and programs are OpenProject Enterprise (Premium). Without a token OpenProject shows its upsell instead
// of the wizard; those tests then skip, and PLANNIQ_E2E_PORTFOLIO names an existing portfolio for the train.
const { test, expect } = require("@playwright/test");

const UPSELL = "Available starting with the Premium enterprise plan.";
let enterprise = true;
// The identifier OpenProject gave each workspace this run, by label.
const identifiers = {};

const run = Date.now().toString(36);
const name = (label) => `${label} ${run}`;
const identifier = (label) => `${label}-${run}`.toLowerCase().replace(/[^a-z0-9-]+/g, "-");

// New project from the plus menu's address, through planniq's page and every step of OpenProject's wizard.
async function create(page, { choice, way, level, parent, label }) {
  await page.goto("/projects/new");
  // Since change projects-list the chooser opens as a dialog over Projects.
  await expect(page).toHaveURL(/\/projects\?new=1/);
  const form = page.locator("#planniq-new-project");
  await form.locator("label", { has: page.locator(`input[name=choice][value=${choice}]`) }).click();
  await form.locator("label", { has: page.locator(`input[name=way][value=${way}]`) }).click();
  if (level) await form.locator("select[name=portfolio_level]").selectOption(level);
  if (parent) await form.locator("select[name=parent_id]").selectOption({ label: parent });
  await form.locator("[data-planniq-submit]").click();

  // OpenProject's wizard (a template step for some types, then the name), or its Enterprise upsell. isVisible does
  // not wait, so wait for whichever of the three appears first.
  const upsell = page.getByText(UPSELL);
  const blank = page.locator("#template_id_blank");
  await expect(upsell.or(blank).or(page.locator("#project_name"))).toBeVisible();
  if (await upsell.isVisible()) {
    enterprise = false;
    return false;
  }
  if (await blank.isVisible()) {
    await blank.check();
    await page.locator("button[name=next_section]").click();
  }
  await page.fill("#project_name", name(label));
  // OpenProject makes the identifier from the name when the name field loses the focus, and sometimes locks the
  // field; then it is read, not typed.
  await page.locator("#project_name").press("Tab");
  const field = page.locator("#project_identifier");
  if (await field.isEditable()) await field.fill(identifier(label));
  await expect(field).not.toHaveValue("");
  const made = await field.inputValue();
  await page.locator("button[name=finish]").click();
  await expect(page).toHaveURL(new RegExp(`/(projects|programs|portfolios)/${made}`));
  identifiers[label] = made;
  return true;
}

// The portfolio the train goes under: the one this run made, or PLANNIQ_E2E_PORTFOLIO without Enterprise.
const portfolio = () => (enterprise ? name("Portfolio") : process.env.PLANNIQ_E2E_PORTFOLIO);

async function api(page, method, url, data) {
  const response = await page.request.fetch(url, {
    method,
    headers: { "X-Requested-With": "XMLHttpRequest", "Content-Type": "application/json" },
    data: data ? JSON.stringify(data) : undefined,
  });
  return { status: response.status(), json: await response.json().catch(() => null) };
}

test.describe.serial("New project", () => {
  test("the choice page shows the ways of working that fit, as OpCreateProject does", async ({ page }) => {
    await page.goto("/projects/new");
    const form = page.locator("#planniq-new-project");
    await form.locator("label", { has: page.locator("input[name=choice][value=team]") }).click();
    await expect(form.locator("[data-planniq-fits]:visible")).toHaveCount(2);
    await expect(form.locator("[data-planniq-submit]")).toHaveText("Create Scrum team");
    await expect(form.locator("[data-planniq-gets]:visible")).toContainText("Burndown");
  });

  test("a portfolio is OpenProject's own portfolio", async ({ page }) => {
    const made = await create(page, { choice: "portfolio", way: "classic", level: "portfolio", label: "Portfolio" });
    test.skip(!made, "portfolios need an OpenProject Enterprise token (Premium)");
    const { json } = await api(page, "GET", `/api/v3/workspaces/${identifiers.Portfolio}`);
    expect(json?._type || json?.workspaceType).toMatch(/Portfolio|portfolio/);
  });

  test("Create a program: a program under the portfolio", async ({ page }) => {
    test.skip(!enterprise, "programs need an OpenProject Enterprise token (Premium)");
    await create(page, { choice: "portfolio", way: "classic", level: "program", parent: portfolio(), label: "Program" });
    await expect(page.locator(".thematiq-project--label")).toHaveText("Program");
  });

  test("a release train under the portfolio", async ({ page }) => {
    test.skip(!portfolio(), "no portfolio: set PLANNIQ_E2E_PORTFOLIO or use an Enterprise token");
    await create(page, { choice: "subproject", way: "art", parent: portfolio(), label: "Train" });
    await expect(page.locator(".thematiq-project--label")).toHaveText("Release train");
  });

  test("Create a Scrum team: a Scrum team under the release train, with its modules", async ({ page }) => {
    test.skip(!portfolio(), "no release train without a portfolio");
    await create(page, { choice: "team", way: "scrum", parent: name("Train"), label: "Team" });
    await expect(page.locator(".thematiq-project--label")).toHaveText("Scrum team");
    const menu = page.locator("#main-menu");
    await expect(menu.getByRole("link", { name: "Backlogs", exact: true })).toBeVisible();
    await expect(menu.getByRole("link", { name: "Boards", exact: true })).toBeVisible();
    await expect(menu.getByRole("link", { name: "Team planner", exact: true })).toBeVisible();
  });

  test("A Scrum team under a project is refused in plain words", async ({ page }) => {
    test.skip(!portfolio(), "no Scrum team without a release train");
    const project = await api(page, "POST", "/api/v3/projects", { name: name("Project"), identifier: identifier("Project") });
    expect(project.status).toBe(201);
    const team = await api(page, "GET", `/api/v3/projects/${identifiers.Team}`);
    const moved = await api(page, "PATCH", `/api/v3/projects/${team.json.id}`, {
      _links: { parent: { href: project.json._links.self.href } },
    });
    expect(moved.status).toBe(422);
    expect(JSON.stringify(moved.json)).toContain("A Scrum team sits under a release train.");
  });
});
