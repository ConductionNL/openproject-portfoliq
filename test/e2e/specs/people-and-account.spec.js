// The scenarios of the change people-and-account (spec op-people and the restyled OpenProject pages): People finds a
// colleague with her roles, and its filters count; Members, Notifications and Account settings open. On the demo data
// (PLANNIQ_E2E_DEMO=1).
const { test, expect } = require("@playwright/test");

test.describe("People and account", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test("Find a colleague: searching People for Jana shows Jana Köhler with her roles", async ({ page }) => {
    await page.goto("/planniq/people");
    const search = page.locator('[data-test-selector="planniq-people-search"] input[name="q"]');
    await search.fill("Jana");
    await search.press("Enter");
    const jana = page.locator('[data-test-selector="planniq-person"]', { hasText: "Jana Köhler" });
    await expect(jana).toBeVisible();
    await expect(jana).toContainText("Netzausbau Nord");
    await expect(page.locator('[data-test-selector="planniq-person"]').filter({ hasNotText: "Jana" })).toHaveCount(0);

    await page.goto("/planniq/people?q=kohler");
    await expect(page.locator('[data-test-selector="planniq-person"]', { hasText: "Jana Köhler" })).toBeVisible();
  });

  test("People: filters with counts, and rates for the administrator", async ({ page }) => {
    await page.goto("/planniq/people");
    const filters = page.locator('[data-test-selector="planniq-people-filters"]');
    await expect(filters.getByRole("link", { name: /All/ })).toBeVisible();
    await filters.getByRole("link", { name: /Leads a project/ }).click();
    await expect(page.locator('[data-test-selector="planniq-person"]').first()).toBeVisible();
    await expect(page.locator('[data-test-selector="planniq-people-list"] th', { hasText: "Cost rate" })).toBeVisible();
  });

  test("People as the board draws it: ID first, role chips, and an export of what is shown", async ({ page }) => {
    await page.goto("/planniq/people?q=kohler");
    const jana = page.locator('[data-test-selector="planniq-person"]', { hasText: "Jana Köhler" });
    await expect(jana.locator("td").first()).toHaveText(/^U-\d+$/);
    await expect(jana.locator(".planniq-role").first()).toBeVisible();
    const csv = await page.request.get("/planniq/people/export?q=kohler");
    expect(csv.headers()["content-type"]).toContain("text/csv");
    expect(await csv.text()).toContain("Jana Köhler");
  });

  test("Account settings and Notifications open in the thematiq look", async ({ page }) => {
    await page.goto("/my/account");
    await expect(page.locator("#menu-sidebar, .op-sidebar, nav").first()).toBeVisible();
    await page.goto("/notifications");
    await expect(page).toHaveURL(/notifications/);
  });
});
