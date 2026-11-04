// The scenarios of the change resources (spec op-resource-management): capacity across projects per week, red over
// capacity; Allocate says whether a person fits; people set their own availability and time off. On the demo data
// (PLANNIQ_E2E_DEMO=1, with rake planniq:demo_resources). The allocation it saves is removed by the e2e cleanup; the
// time off it adds it removes itself.
const { test, expect } = require("@playwright/test");

test.describe.serial("Resource management", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  const row = (page, name) => page.locator(`[data-test-selector="planniq-capacity-row"][data-person="${name}"]`);

  test("Over capacity: a person allocated more than their capacity shows red, and Allocate warns", async ({ page }) => {
    await page.goto("/planniq/resources");
    await expect(row(page, "Tom Achterberg").locator(".planniq-capacity__cell--over").first()).toBeVisible();
    await expect(row(page, "Henrik Vogel").locator(".planniq-capacity__cell--over")).toHaveCount(0);

    await page.goto("/planniq/resources?tab=allocate");
    const form = page.locator('[data-test-selector="planniq-allocate"]');
    await form.locator('select[name="principal_id"]').selectOption({ label: "Priya Raman" });
    await form.locator('select[name="project_id"]').selectOption({ label: "Team Lyon" });
    await form.locator('input[name="hours"]').fill("16");
    await form.getByRole("button", { name: "Check the fit" }).click();
    await expect(page.locator('[data-test-selector="planniq-fit"]')).toContainText("Priya Raman does not fit.");
    await expect(page.locator('[data-test-selector="planniq-allocate"]').getByRole("button", { name: "Allocate anyway" })).toBeVisible();
  });

  test("Allocate a person who fits", async ({ page }) => {
    await page.goto("/planniq/resources?tab=allocate");
    const form = page.locator('[data-test-selector="planniq-allocate"]');
    await form.locator('select[name="principal_id"]').selectOption({ label: "Henrik Vogel" });
    await form.locator('select[name="project_id"]').selectOption({ label: "Team Core" });
    await form.locator('input[name="hours"]').fill("8");
    await form.getByRole("button", { name: "Check the fit" }).click();
    await expect(page.locator('[data-test-selector="planniq-fit"]')).toContainText("Henrik Vogel has room for 8 h a week.");
    await page.locator('[data-test-selector="planniq-allocate"]').getByRole("button", { name: "Allocate", exact: true }).click();
    await expect(page.getByText("Henrik Vogel is allocated.").first()).toBeVisible();
    await expect(row(page, "Henrik Vogel")).toContainText("Team Core");
  });

  test("People set their own availability and time off", async ({ page }) => {
    await page.goto("/planniq/availability");
    const form = page.locator('[data-test-selector="planniq-availability"]');
    await form.locator('input[name="note"]').first().fill("Mornings for meetings");
    await form.getByRole("button", { name: "Save" }).first().click();
    await expect(page.getByText("Your availability is saved.").first()).toBeVisible();
    await expect(page.locator('input[name="note"]').first()).toHaveValue("Mornings for meetings");

    const off = page.locator('[data-test-selector="planniq-time-off"]');
    await off.locator('input[name="from"]').fill("2030-01-07");
    await off.locator('input[name="to"]').fill("2030-01-11");
    await off.getByRole("button", { name: "Add time off" }).click();
    const item = page.locator('[data-test-selector="planniq-time-off"] li', { hasText: "2030" });
    await expect(item).toBeVisible();
    await item.getByRole("button", { name: "Delete" }).click();
    await expect(page.locator('[data-test-selector="planniq-time-off"] li', { hasText: "2030" })).toHaveCount(0);
  });
});
