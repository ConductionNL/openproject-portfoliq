// The scenario of the change workflows (spec op-workflows): an administrator builds a workflow on the canvas, and
// approving a request runs the demo workflow that makes a project folder in Nextcloud and logs the run. The dev
// instance has no Nextcloud, so the folder step is logged as skipped. On the demo data (PLANNIQ_E2E_DEMO=1, with rake
// planniq:demo_workflows); the e2e cleanup removes the request, the workflow and its runs.
const { test, expect } = require("@playwright/test");

// The approver is whoever runs the test, so its Decisions list holds the request.
const APPROVER = process.env.PLANNIQ_E2E_USER || "admin";
const NAME = `Ask the admin (e2e ${Date.now().toString(36)})`;
const SUBJECT = `Workflow request (e2e ${Date.now().toString(36)})`;
// Opens the runs of a workflow from the list, waiting for its canvas first.
async function runsOf(page, name) {
  await page.goto("/flows");
  await page.getByRole("link", { name }).click();
  await expect(page.locator('[data-test-selector="planniq-workflow"] h2')).toHaveText(name);
  await page.locator(".planniq-workflows__runs").click();
  await expect(page.getByRole("heading", { name: `Runs of ${name}` })).toBeVisible();
}

const API = { "X-Requested-With": "XMLHttpRequest", "Content-Type": "application/json" };

test.describe.serial("Workflows", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test.afterAll(async ({ browser }) => {
    const page = await browser.newPage({ storageState: ".auth/admin.json" });
    await page.goto("/flows");
    const link = page.getByRole("link", { name: NAME });
    if (await link.count()) {
      await page.goto(await link.getAttribute("href"));
      const card = page.locator('[data-test-selector="planniq-workflow"]', { hasText: NAME });
      page.once("dialog", (d) => d.accept());
      await card.getByRole("button", { name: "Delete" }).click();
      await expect(page.getByRole("link", { name: NAME })).toHaveCount(0);
    }
    await page.close();
  });

  test("Build a workflow on the canvas: a trigger, an approval and its branches", async ({ page }) => {
    await page.goto("/flows");
    await page.locator(".planniq-workflows__new > summary").click();
    const form = page.locator(".planniq-workflows__new form");
    await form.locator('input[name="name"]').fill(NAME);
    await form.locator('select[name="event"]').selectOption("status_reached");
    await form.locator('select[name="trigger_type"]').selectOption("Request");
    await form.locator('select[name="status"]').selectOption("Ready for decision");
    await form.getByRole("button", { name: "Create" }).click();
    const canvas = page.locator('[data-test-selector="planniq-workflow-canvas"]');
    await expect(canvas.locator('[data-test-selector="planniq-canvas-trigger"]')).toContainText("A work item of Request reaches Ready for decision");

    const add = (path) => canvas.locator(`[data-test-selector="planniq-canvas-add"][data-path="${path}"]`);
    await add("0").locator("summary").click();
    await add("0").locator('select[name="step"]').selectOption("approval");
    await add("0").locator('input[name="approvers"]').fill(APPROVER);
    await add("0").getByRole("button", { name: "Add a step" }).click();
    await expect(canvas.locator('[data-test-selector="planniq-canvas-step"]')).toContainText(`Approval by ${APPROVER}`);

    await add("0.approved.0").locator("summary").click();
    await add("0.approved.0").locator('select[name="step"]').selectOption("action:notify");
    await add("0.approved.0").locator('input[name="value"]').fill("{subject} was approved by the workflow.");
    await add("0.approved.0").getByRole("button", { name: "Add a step" }).click();
    await expect(canvas.locator('[data-test-selector="planniq-canvas-approved"]')).toContainText("Notify");
    await expect(canvas.locator('[data-test-selector="planniq-canvas-rejected"] [data-test-selector="planniq-canvas-step"]')).toHaveCount(0);

    await page.locator(".planniq-workflows__switch").click();
    await expect(page.locator(".planniq-workflows__switch")).toHaveText("On");
  });

  test("A request is approved: the folder workflow runs and its run is logged", async ({ page }) => {
    // A new request in the project of a demo request.
    const demo = await (await page.request.get("/api/v3/work_packages?filters=" + encodeURIComponent(JSON.stringify([{ subject: { operator: "~", values: ["Appointment booking for citizens"] } }])), { headers: API })).json();
    const source = demo._embedded.elements[0];
    const made = await page.request.post("/api/v3/work_packages", { headers: API,
      data: JSON.stringify({ subject: SUBJECT, _links: { project: source._links.project, type: source._links.type } }) });
    expect(made.status()).toBe(201);

    // Intake: Scoring, then Ready for decision; the workflow asks the admin to approve.
    await page.goto("/intake");
    const card = () => page.locator('[data-test-selector="planniq-request-card"]', { hasText: SUBJECT });
    const side = page.locator('[data-test-selector="planniq-request"]');
    await card().getByRole("link", { name: SUBJECT }).click();
    await side.getByRole("button", { name: "Start scoring" }).click();
    await card().getByRole("link", { name: SUBJECT }).click();
    await side.getByRole("button", { name: "Finish scoring" }).click();
    await expect(card()).toBeVisible();

    await page.goto("/decisions");
    await page.getByRole("link", { name: SUBJECT }).click();
    await page.getByRole("link", { name: "Open to decide" }).click();
    await page.locator('[data-test-selector="planniq-decide-form"]').getByRole("button", { name: "Approve" }).click();
    await expect(page.locator('[data-test-selector="planniq-decision-state"]')).toHaveText("Approved");

    // The approved request ran the demo workflow: the folder step is logged (skipped without Nextcloud).
    await runsOf(page, "Project folder for approved requests");
    const run = page.locator('[data-test-selector="planniq-run"]', { hasText: SUBJECT });
    await expect(run).toContainText("Done");
    await expect(run).toContainText("Nextcloud is not linked");
    await expect(run.locator('[data-test-selector="planniq-run-step"]')).toHaveCount(2);

    // And the canvas workflow went down its approved branch.
    await runsOf(page, NAME);
    const own = page.locator('[data-test-selector="planniq-run"]', { hasText: SUBJECT });
    await expect(own).toContainText("Done");
    await expect(own).toContainText("was approved by the workflow");
  });
});
