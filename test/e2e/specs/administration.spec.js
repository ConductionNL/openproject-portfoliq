// The scenarios of the change administration (specs op-admin-roles, op-work-item-types, op-administration): copying
// a standard role makes a custom role with the same permissions; the types page shows nineteen types in five groups;
// a project's settings show Information, Modules and Versions. On the demo data (PLANNIQ_E2E_DEMO=1, with
// rake planniq:seed for the standard roles); the e2e cleanup removes the copies.
const { test, expect } = require("@playwright/test");

test.describe.serial("Administration", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test("Copy a role: Release train engineer becomes a custom role with the same permissions", async ({ page }) => {
    await page.goto("/admin/role_overview");
    await expect(page.locator('[data-test-selector="planniq-role-group"]')).toHaveCount(5);
    const rte = page.locator('[data-test-selector="planniq-role"]', { hasText: "Release train engineer" });
    await rte.locator("summary").click();
    const permissions = await rte.getAttribute("data-permissions");
    expect(Number(permissions)).toBeGreaterThan(0);
    await rte.getByRole("button", { name: "Copy as custom role" }).click();
    const copy = page.locator('[data-test-selector="planniq-custom-role"]', { hasText: /Release train engineer \(custom( \d+)?\)/ }).last();
    await expect(copy).toBeVisible();
    await expect(copy).toHaveAttribute("data-permissions", permissions);
  });

  test("Types: nineteen types in five groups, with their ID and workflow", async ({ page }) => {
    await page.goto("/admin/type_overview");
    await expect(page.locator('[data-test-selector="planniq-type-group"]')).toHaveCount(5);
    await expect(page.locator('[data-test-selector="planniq-type-row"]')).toHaveCount(19);
    const request = page.locator('[data-test-selector="planniq-type-row"]', { hasText: "REQ-n" });
    await expect(request).toContainText("Ready for decision");
  });

  test("Open settings: Information, Modules and Versions show as tabs", async ({ page }) => {
    await page.goto("/projects/northwind-rollout-lyon/settings/general");
    const tabs = page.locator(".thematiq-settings-tabs, [data-test-selector='thematiq-settings-tabs']").first();
    await expect(tabs).toBeVisible();
    for (const name of ["Information", "Modules", "Versions"]) await expect(tabs.getByRole("link", { name })).toBeVisible();
  });
});
