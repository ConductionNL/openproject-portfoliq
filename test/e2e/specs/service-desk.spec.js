// The scenario of the change service-desk (spec op-service-desk): requests per queue with their SLA time left and the
// work that solves them; a high request with an hour left shows amber, and red once its time has passed; a person
// files a request in the portal. On the demo data (PLANNIQ_E2E_DEMO=1, with rake planniq:demo_desk); the e2e cleanup
// sets the demo's SLA from now again and undoes the links.
const { test, expect } = require("@playwright/test");

const SUBJECT = `Printer on floor 3 is offline (e2e ${Date.now().toString(36)})`;
const row = (page, text) => page.locator('[data-test-selector="planniq-desk-row"]', { hasText: text });

test.describe.serial("Service desk", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test("SLA runs out: an hour left is amber, a passed time is red", async ({ page }) => {
    await page.goto("/planniq/service_desk");
    const soon = row(page, "Sign in with the state account for Nextcloud").locator('[data-test-selector="planniq-sla"]');
    await expect(soon).toHaveText("1 h left");
    await expect(soon).toHaveClass(/planniq-sla--at_risk/);
    const late = row(page, "Map export without the cable layer").locator('[data-test-selector="planniq-sla"]');
    await expect(late).toHaveText("Breached 6 h ago");
    await expect(late).toHaveClass(/planniq-sla--breached/);
    await expect(row(page, "Cannot open project folder after rename").locator('[data-test-selector="planniq-solved-in"]')).toContainText("Folder link breaks on rename");

    await page.locator('[data-test-selector="planniq-desk-queues"]').getByRole("link", { name: /SLA breached/ }).click();
    await expect(page.locator('[data-test-selector="planniq-desk-row"]')).toHaveCount(2);
    await page.locator('[data-test-selector="planniq-desk-filter"]').click();
    await page.locator('[data-test-selector="planniq-desk-filters"] select[name="kind"]').selectOption("incident");
    await expect(page.locator('[data-test-selector="planniq-desk-row"]')).toHaveCount(2);
  });

  test("File a request in the portal; the desk takes it, links it and sends an idea to Intake", async ({ page }) => {
    await page.goto("/planniq/portal");
    const form = page.locator('[data-test-selector="planniq-portal-incident"]');
    await form.locator("summary").click();
    await form.locator('input[name="subject"]').fill(SUBJECT);
    await form.locator('select[name="priority"]').selectOption("High");
    await form.getByRole("button", { name: "Send" }).click();
    await expect(page.locator(".op-toast, .flash, [role=alert]").first()).toContainText("Your request is SD-");
    await expect(page.locator('[data-test-selector="planniq-portal-mine"]')).toContainText(SUBJECT);

    await page.goto("/planniq/service_desk");
    const solver = await row(page, "Gantt PDF misses the last weeks").locator('[data-test-selector="planniq-solved-in"] a').first().textContent();
    const number = solver.match(/#(\d+)/)[1];
    await page.goto("/planniq/service_desk?queue=unassigned");
    const filed = row(page, SUBJECT);
    await expect(filed.locator('[data-test-selector="planniq-sla"]')).toHaveText(/h left/);
    await filed.locator("summary", { hasText: "Link" }).click();
    await filed.locator('input[name="work_package_id"]').fill(number);
    await filed.getByRole("button", { name: "Link" }).click();
    await expect(row(page, SUBJECT).locator('[data-test-selector="planniq-solved-in"]')).toContainText("Gantt PDF export");
    await row(page, SUBJECT).getByRole("button", { name: "Take it" }).click();
    await page.goto("/planniq/service_desk?queue=mine");
    await expect(row(page, SUBJECT)).toBeVisible();

    await page.goto("/planniq/service_desk?queue=ideas");
    await row(page, "Dark mode for OpenProject").getByRole("button", { name: "To Intake" }).click();
    await expect(row(page, "Dark mode for OpenProject").locator('[data-test-selector="planniq-solved-in"]')).toContainText("Intake");
    await page.goto("/planniq/intake");
    await expect(page.locator('[data-test-selector="planniq-request-card"]', { hasText: "Dark mode for OpenProject" })).toBeVisible();
  });
});
