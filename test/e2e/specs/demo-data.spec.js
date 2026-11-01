// The scenario of the change demo-data (spec op-demo-data): after rake planniq:demo[schleswig_holstein], Projects shows
// the twin's portfolios and rows, and the wikis hold the twin's pages. Runs only on a seeded instance
// (PLANNIQ_E2E_DEMO=1); the refusal on a full instance is a unit of the rake task, checked by hand.
const { test, expect } = require("@playwright/test");

test.describe("Demo data of Schleswig-Holstein", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test("Seed Schleswig-Holstein: Projects shows the portfolios, programs and projects of OpProjects", async ({ page }) => {
    await page.goto("/projects");
    const list = page.locator("#planniq-projects-list");
    for (const portfolio of ["Customer rollouts", "Product", "Digital Schleswig-Holstein", "Internal"]) {
      await expect(list.locator(".thematiq-list__group", { hasText: portfolio }).first()).toBeVisible();
    }
    const netz = list.locator("tr.thematiq-list__row", { hasText: "Netzausbau Nord" });
    await expect(netz).toContainText("Jana Köhler");
    await expect(netz).toContainText("At risk");
    await expect(netz).toContainText("35%");
    await expect(netz).toContainText("30 Oct 2026");
    const program = list.locator("tr.thematiq-list__row", { hasText: "Data centre move Kiel" });
    const project = list.locator("tr.thematiq-list__row", { hasText: "Server migration Kiel" });
    await expect(program).toContainText("Program");
    await expect(project).toHaveAttribute("data-level", String(Number(await program.getAttribute("data-level")) + 1));
    await expect(list.locator("tr.thematiq-list__row", { hasText: "Malmo Energi pilot" })).toContainText("wanted 1 Feb 2027");
  });

  test("the wikis hold the twin's pages", async ({ page }) => {
    await page.goto("/projects/northwind-rollout-lyon/wiki/ways-of-working");
    await expect(page.locator("#content")).toContainText("PM² governance and agile delivery");
    await page.goto("/projects/network-migration/wiki/openproject-object-guide");
    await expect(page.locator("#content")).toContainText("Everything is a project");
  });
});
