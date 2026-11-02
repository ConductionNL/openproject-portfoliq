// The scenarios of the change decisions-intake (specs op-decisions, op-intake, op-logs): Decisions as an inbox where
// the last approver of a gate moves the project into its next phase, Intake that scores requests with WSJF, and a
// project's logs with a risk heat map. On the demo data (PLANNIQ_E2E_DEMO=1, with rake planniq:demo_decisions); the
// e2e cleanup puts the gate, the asked change and the score back.
const { test, expect } = require("@playwright/test");

test.describe.serial("Decisions and intake", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test("Approve a gate: the decision moves to the log as Approved and the project enters its next phase", async ({ page }) => {
    await page.goto("/planniq/decisions");
    const row = page.locator('[data-test-selector="planniq-decision-row"]', { hasText: "Gate: Ready for closing, Customs data model 2027" });
    await row.getByRole("link", { name: "Gate: Ready for closing, Customs data model 2027" }).click();
    const form = page.locator('[data-test-selector="planniq-decide-form"]');
    await form.locator("#decision-comment").fill("Routes and prices are right.");
    await form.getByRole("button", { name: "Approve" }).click();
    await expect(page.locator('[data-test-selector="planniq-decision-state"]')).toHaveText("Approved");
    await page.goto("/planniq/decisions?tab=log");
    await expect(page.locator('[data-test-selector="planniq-decision-list"]')).toContainText("Gate: Ready for closing, Customs data model 2027");
    await page.goto("/projects/customs-data-model-2027");
    await expect(page.locator('.planniq-phase[aria-current="step"] .planniq-phase__name')).toHaveText("Closing");
  });

  test("Ask for changes sends a decision back; it waits for others", async ({ page }) => {
    await page.goto("/planniq/decisions");
    await page.getByRole("link", { name: "Move the Lyon phase 3 sites to January" }).click();
    await page.locator('[data-test-selector="planniq-decide-form"]').getByRole("button", { name: "Ask for changes" }).click();
    await expect(page.locator('[data-test-selector="planniq-decision-state"]')).toHaveText("Changes asked");
    await page.goto("/planniq/decisions?tab=others");
    await expect(page.locator('[data-test-selector="planniq-decision-list"]')).toContainText("Move the Lyon phase 3 sites to January");
  });

  test("Score a request: the four fields give its WSJF", async ({ page }) => {
    await page.goto("/planniq/intake");
    const card = page.locator('[data-test-selector="planniq-request-card"]', { hasText: "Appointment booking for citizens" });
    await expect(card.locator('[data-test-selector="planniq-wsjf"]')).toHaveText("Not scored yet");
    await card.locator("summary").click();
    for (const [name, value] of [["value", "8"], ["time", "5"], ["risk", "3"], ["size", "4"]]) await card.locator(`input[name="${name}"]`).fill(value);
    await card.getByRole("button", { name: "Save" }).click();
    await expect(page.locator('[data-test-selector="planniq-request-card"]', { hasText: "Appointment booking for citizens" }).locator('[data-test-selector="planniq-wsjf"]')).toHaveText("WSJF 4.0");
    await expect(page.locator('[data-test-selector="planniq-intake-column"]')).toHaveCount(5);
  });

  test("Requested projects are decided in Decisions, and a project keeps its logs", async ({ page }) => {
    await page.goto("/planniq/decisions?tab=requests");
    await expect(page.locator('[data-test-selector="planniq-request"]', { hasText: "Malmo Energi pilot" })).toBeVisible();
    await page.goto("/projects/northwind-rollout-lyon/planniq/logs");
    const risk = page.locator('[data-test-selector="planniq-log-row"]', { hasText: "Folder links break on rename" });
    await expect(risk.locator(".planniq-rating--high")).toHaveText("16");
    await expect(page.locator('[data-test-selector="planniq-heat-map"] .planniq-heat__cell', { hasText: "1" }).first()).toBeVisible();
    await page.locator('[data-test-selector="planniq-log-tabs"]').getByRole("link", { name: /Issues/ }).click();
    await expect(page.locator('[data-test-selector="planniq-log-list"]')).toContainText("Two departments still on the old mail server");
  });
});
