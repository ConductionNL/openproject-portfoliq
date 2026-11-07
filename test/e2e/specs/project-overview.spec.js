// The scenarios of the change project-overview (specs op-project-overview, op-agifall-project): a project's overview
// starts with the frame of its way of working, then the shared cards; a project without phases keeps OpenProject's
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
    const phases = page.locator('[data-test-selector="planniq-phases"] .planniq-phase__name');
    await expect(phases).toHaveText(["Initiating", "Planning", "Executing", "Closing"]);
    await expect(page.locator(".planniq-phase__gate").first()).toContainText("Ready for planning");
  });

  test("a project without phases keeps OpenProject's overview", async ({ page }) => {
    await page.goto("/projects/service-desk");
    await expect(page.locator('[data-test-selector="planniq-overview"]')).toHaveCount(0);
  });

  test.describe("on the demo data", () => {
    test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

    test("A PM² project: its four phases with one current, then the shared cards", async ({ page }) => {
      await page.goto("/projects/northwind-rollout-lyon");
      await expect(page.locator(".planniq-phase")).toHaveCount(4);
      await expect(page.locator('.planniq-phase[aria-current="step"]')).toHaveCount(1);
      for (const card of ["planniq-by-status", "planniq-members", "planniq-milestones", "planniq-activity"]) {
        await expect(page.locator(`[data-test-selector="${card}"]`)).toBeVisible();
      }
      await expect(page.locator('[data-test-selector="planniq-milestones"]')).toContainText("Go-live Lyon phase 2");
    });

    test("A program lists its projects", async ({ page }) => {
      await page.goto("/projects/data-centre-move-kiel");
      const subprojects = page.locator('[data-test-selector="planniq-subprojects"]');
      await expect(subprojects).toContainText("Server migration Kiel");
      await expect(subprojects).toContainText("Network migration");
    });

    test("Activity is grouped by day", async ({ page }) => {
      await page.goto("/projects/northwind-rollout-lyon");
      await expect(page.locator(".planniq-activity__day").first()).toBeVisible();
      await expect(page.locator('[data-test-selector="planniq-activity"] .planniq-chip').first()).toBeVisible();
    });
  });
});
