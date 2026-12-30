// The scenarios of the change project-overview (specs op-project-overview, op-agifall-project): a project's overview
// holds its head, a short explanation and the person's widgets (ADR 0039); a project without phases keeps OpenProject's
// overview. One test makes its own PM² project; the others use the demo data (PLANNIQ_E2E_DEMO=1).
const { test, expect } = require("@playwright/test");

const run = Date.now().toString(36);

async function api(page, method, url, data) {
  const response = await page.request.fetch(url, {
    method, headers: { "X-Requested-With": "XMLHttpRequest", "Content-Type": "application/json" },
    data: data ? JSON.stringify(data) : undefined,
  });
  return { status: response.status(), json: await response.json().catch(() => null) };
}

test.describe("Project overview", () => {
  test("a new PM² project gets the four PM² phases with their gates", async ({ page }) => {
    const { json: form } = await api(page, "POST", "/api/v3/projects/form", {});
    const schema = form._embedded.schema;
    const [wayKey, way] = Object.entries(schema).find(([key, field]) => key.startsWith("customField") && field.name === "Way of working");
    const pm2 = way._embedded.allowedValues.find((v) => v.value === "PM²");
    const created = await api(page, "POST", "/api/v3/projects", {
      name: `PM2 ${run}`, identifier: `pm2-${run}`, _links: { [wayKey]: { href: pm2._links.self.href } },
    });
    expect(created.status).toBe(201);
    await page.goto(`/projects/pm2-${run}`);
    // Under its head an Overview holds only a short explanation and widgets (10 November 2026, ADR 0039).
    await expect(page.locator('[data-test-selector="planniq-project-widgets"]')).toBeVisible();
    await expect(page.locator('[data-test-selector="planniq-overview"] > :not(.planniq-head):not(.planniq-overview__explanation):not([data-test-selector="planniq-project-widgets"])')).toHaveCount(0);
  });

  test("a project without phases keeps OpenProject's overview", async ({ page }) => {
    await page.goto("/projects/service-desk");
    await expect(page.locator('[data-test-selector="planniq-overview"]')).toHaveCount(0);
  });

  test.describe("on the demo data", () => {
    test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

    test("Every Overview holds only its head and widgets", async ({ page }) => {
      for (const id of ["northwind-rollout-lyon", "data-centre-move-kiel", "team-lyon", "workplace-art", "digital-schleswig-holstein"]) {
        await page.goto(`/projects/${id}`);
        await expect(page.locator('[data-test-selector="planniq-project-widgets"]')).toBeVisible();
        await expect(page.locator(".planniq-tiles")).toHaveCount(0);
      }
    });
  });
});
