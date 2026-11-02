// The scenarios of the change delivery (spec op-delivery): Start work makes a branch named after the work item in
// Forgejo and shows it; a production deploy that a pipeline reports waits until it is approved in Decisions, and the
// pipeline's approval step then hears "approved". On the demo data with the dev Forgejo (docker/forgejo-setup.sh);
// the deploy test needs the pipeline token in PLANNIQ_E2E_DELIVERY_TOKEN. The e2e cleanup removes what they make.
const { test, expect } = require("@playwright/test");

const STAMP = Date.now().toString(36);
const API = { "X-Requested-With": "XMLHttpRequest", "Content-Type": "application/json" };

test.describe.serial("Delivery", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test("Start work: a branch named after the work item exists in Forgejo and shows on Development", async ({ page }) => {
    const project = await (await page.request.get("/api/v3/projects/northwind-rollout-lyon", { headers: API })).json();
    const types = await (await page.request.get(`/api/v3/projects/${project.id}/types`, { headers: API })).json();
    const task = types._embedded.elements.find((t) => t.name === "Task") || types._embedded.elements[0];
    const made = await page.request.post("/api/v3/work_packages", { headers: API,
      data: JSON.stringify({ subject: `Show the folder owner (e2e ${STAMP})`, _links: { project: { href: project._links.self.href }, type: { href: task._links.self.href } } }) });
    expect(made.status()).toBe(201);
    const wp = await made.json();

    await page.goto(`/work_packages/${wp.id}/planniq/development`);
    await expect(page.locator('[data-test-selector="planniq-dev-branch"]')).toContainText(`op-${wp.id}-show-the-folder-owner-e2e`);
    await page.locator('[data-test-selector="planniq-start-work"]').click();
    await expect(page.locator('[data-test-selector="planniq-dev-branch"] code')).toHaveText(new RegExp(`^op-${wp.id}-show-the-folder-owner-e2e`));
    await expect(page.locator('[data-test-selector="planniq-start-work"]')).toHaveCount(0);

    await page.goto("/projects/northwind-rollout-lyon/planniq/delivery");
    await expect(page.locator('[data-test-selector="planniq-delivery-branches"]')).toContainText(`op-${wp.id}-`);
    await expect(page.locator('[data-test-selector="planniq-pull"]', { hasText: "Keep folder links on rename" })).toBeVisible();
  });

  test("Approve a deploy: the pipeline's approval step goes on once the release manager approves", async ({ page }) => {
    test.skip(!process.env.PLANNIQ_E2E_DELIVERY_TOKEN, "set PLANNIQ_E2E_DELIVERY_TOKEN to the pipeline token");
    const pipeline = { Authorization: `Bearer ${process.env.PLANNIQ_E2E_DELIVERY_TOKEN}`, "Content-Type": "application/json" };
    const version = `9.9.${parseInt(STAMP.slice(-4), 36)}`;
    const made = await page.request.post("/planniq/api/deploys", { headers: pipeline,
      data: JSON.stringify({ project: "northwind-rollout-lyon", version, environment: "production" }) });
    expect(made.status()).toBe(201);
    const deploy = await made.json();
    const answer = async () => (await (await page.request.get(`/planniq/api/deploys/${deploy.id}`, { headers: pipeline })).json()).answer;
    expect(await answer()).toBe("waiting");
    expect((await page.request.get(`/planniq/api/deploys/${deploy.id}`)).status()).toBe(401);

    await page.goto("/projects/northwind-rollout-lyon/planniq/delivery?tab=pipelines");
    await page.locator('[data-test-selector="planniq-deploy-approvals"]').getByRole("link", { name: `Deploy ${version} to production` }).click();
    await page.locator('[data-test-selector="planniq-decide-form"]').getByRole("button", { name: "Approve" }).click();
    await expect(page.locator('[data-test-selector="planniq-decision-state"]')).toHaveText("Approved");

    expect(await answer()).toBe("approved");
    await page.goto("/projects/northwind-rollout-lyon/planniq/delivery?tab=pipelines");
    await expect(page.locator('[data-test-selector="planniq-environments"]')).toContainText(version);
  });

  test("A failed case in a manual run opens a bug", async ({ page }) => {
    await page.goto("/projects/northwind-rollout-lyon/planniq/delivery?tab=tests");
    await page.locator('[data-test-selector="planniq-test-runs"] input[name="name"]').fill(`Smoke (e2e ${STAMP})`);
    await page.getByRole("button", { name: "Start a manual run" }).click();
    await expect(page.locator('[data-test-selector="planniq-test-run"] h2')).toContainText(`Smoke (e2e ${STAMP})`);
    const item = page.locator('[data-test-selector="planniq-test-case"]', { hasText: "A renamed folder keeps its link" });
    await item.getByRole("button", { name: "Fail" }).click();
    await expect(page.locator('[data-test-selector="planniq-test-case"]', { hasText: "A renamed folder keeps its link" }).getByRole("link", { name: /Bug #\d+/ })).toBeVisible();
    await expect(page.locator('[data-test-selector="planniq-test-summary"]')).toContainText("Failed 1");
  });
});
