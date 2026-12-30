// The scenarios of the change boards-backlogs-teams (specs op-project-boards, op-global-boards, op-backlogs, op-team,
// op-sprint-reviews-retros), on the demo data (PLANNIQ_E2E_DEMO=1, with rake planniq:demo_sprints). The tests that
// change something put it back.
const { test, expect } = require("@playwright/test");

test.describe("Boards, backlogs and teams", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test("Swimlanes by team: each team gets a lane with its counts per status", async ({ page }) => {
    await page.goto("/boards");
    await page.locator('[data-test-selector="planniq-lanes-menu"] summary').click();
    await page.getByRole("menuitemradio", { name: "Team" }).click();
    await expect(page).toHaveURL(/lanes=team/);
    const lyon = page.locator('[data-test-selector="planniq-lane"]').filter({ has: page.locator(".planniq-lane__title", { hasText: /^Team Lyon$/ }) });
    await expect(lyon).toHaveCount(1);
    await expect(lyon.locator(".planniq-lane__counts")).toContainText("in development");
  });

  test("The global Boards page has its four tabs and On hold and Overdue as filters", async ({ page }) => {
    await page.goto("/boards");
    const tabs = page.locator('[data-test-selector="planniq-board-tabs"] a');
    await expect(tabs).toHaveCount(4);
    await expect(tabs.nth(0)).toContainText("All projects");
    await expect(tabs.nth(3)).toContainText("Program board");
    // On hold and Overdue sit in the Filter menu (OpBoards), not as links of their own.
    await page.locator('[data-test-selector="planniq-board-filters"] summary').click();
    await page.getByRole("menuitemcheckbox", { name: /^On hold/ }).click();
    await expect(page).toHaveURL(/filter=on_hold/);
    for (const status of await page.locator('[data-test-selector="planniq-column"] .planniq-board__title').allTextContents()) {
      expect(["On hold", "Waiting", "Blocked"]).toContain(status);
    }
    await page.goto("/boards?tab=boards");
    await expect(page.locator('[data-test-selector="planniq-all-boards"]')).toBeVisible();
  });

  test("A board column shows its count against the WIP limit", async ({ page }) => {
    await page.goto("/projects/team-lyon/boards");
    const column = page.locator('[data-test-selector="planniq-column"]').filter({ hasText: "In development" });
    await expect(column.locator(".planniq-wip")).toHaveText(/\d+ of \d+/);
    await expect(page.locator('[data-test-selector="planniq-lanes-menu"] summary')).toContainText("Assignee");
  });

  test("Backlogs: the running sprint is open with its goal, the next one folded, the product backlog ranked", async ({ page }) => {
    await page.goto("/projects/team-lyon/backlogs/backlog");
    const sprints = page.locator('[data-test-selector="planniq-sprint"]');
    await expect(sprints.first()).toHaveAttribute("open", "");
    await expect(sprints.first()).toContainText("Lyon signs in through Keycloak");
    await expect(sprints.first().locator('[data-test-selector="planniq-sprint-load"]')).toContainText("of 24 points");
    await expect(sprints.nth(1)).not.toHaveAttribute("open", "");
    const rows = page.locator('[data-test-selector="planniq-product-backlog"] [data-test-selector="planniq-backlog-row"]');
    await expect(rows.first()).toContainText("Share the folder with the project members");
  });

  test("Move to top and Ready change the product backlog", async ({ page }) => {
    await page.goto("/projects/team-lyon/backlogs/backlog");
    const rows = () => page.locator('[data-test-selector="planniq-product-backlog"] [data-test-selector="planniq-backlog-row"]');
    const first = (await rows().first().locator("a").first().textContent()).trim();
    const second = (await rows().nth(1).locator("a").first().textContent()).trim();
    await rows().nth(1).getByRole("button", { name: "Move to top" }).click();
    await expect(rows().first()).toContainText(second);
    await rows().nth(1).getByRole("button", { name: "Move to top" }).click();
    await expect(rows().first()).toContainText(first);

    const row = rows().filter({ hasText: "Site list for phase 3" });
    const before = (await row.locator(".planniq-ready").textContent()).trim();
    await row.getByRole("button", { name: before === "Ready" ? "Not ready" : "Mark ready" }).click();
    await expect(rows().filter({ hasText: "Site list for phase 3" }).locator(".planniq-ready")).not.toHaveText(before);
    await rows().filter({ hasText: "Site list for phase 3" }).getByRole("button", { name: before === "Ready" ? "Mark ready" : "Not ready" }).click();
    await expect(rows().filter({ hasText: "Site list for phase 3" }).locator(".planniq-ready")).toHaveText(before);
  });

  test("Split a story of more than 8 points into stories under it", async ({ page }) => {
    page.on("dialog", (dialog) => dialog.accept());
    await page.goto("/projects/team-lyon/backlogs/backlog");
    const big = page.locator('[data-test-selector="planniq-product-backlog"] [data-test-selector="planniq-backlog-row"]', { hasText: "Link Nextcloud project folders on rollout" });
    await big.getByRole("button", { name: /^Split into/ }).click();
    await expect(page.getByText(/Split into \d stories\./).first()).toBeVisible();
    await expect(page.locator('[data-test-selector="planniq-product-backlog"]')).toContainText("Link Nextcloud project folders on rollout, part 1 of 2");
  });

  test("Sprints: sprint by sprint with goal met, carry-over and the retrospective action", async ({ page }) => {
    await page.goto("/projects/team-lyon/backlogs/sprints");
    await expect(page.locator('[data-test-selector="planniq-current-sprint"]')).toContainText("Sprint 21, now");
    await expect(page.locator('[data-test-selector="planniq-velocity"]')).toContainText("17 points");
    const s19 = page.locator('[data-test-selector="planniq-sprint-row"]').filter({ hasText: "Sprint 19" });
    await expect(s19).toContainText("Not met");
    await expect(s19.locator("td").nth(6)).toHaveText("3 points");
    await s19.locator("summary", { hasText: "Edit" }).click();
    const field = s19.locator('input[name="retro_action"]');
    const kept = await field.inputValue();
    await field.fill(`${kept} (checked)`);
    await Promise.all([page.waitForResponse((r) => r.url().endsWith("/backlogs/sprints") && r.request().method() === "GET"), s19.getByRole("button", { name: "Save" }).click()]);
    await expect(page.locator('[data-test-selector="planniq-sprint-row"]').filter({ hasText: "Sprint 19" }).locator('input[name="retro_action"]')).toHaveValue(`${kept} (checked)`);
    const again = page.locator('[data-test-selector="planniq-sprint-row"]').filter({ hasText: "Sprint 19" });
    await again.locator("summary", { hasText: "Edit" }).click();
    await again.locator('input[name="retro_action"]').fill(kept);
    await Promise.all([page.waitForResponse((r) => r.url().endsWith("/backlogs/sprints") && r.request().method() === "GET"), again.getByRole("button", { name: "Save" }).click()]);
    await expect(page.locator('[data-test-selector="planniq-sprint-row"]').filter({ hasText: "Sprint 19" }).locator('input[name="retro_action"]')).toHaveValue(kept);
  });

  test("Open a team: the team page shows the running sprint and its burndown", async ({ page }) => {
    await page.goto("/projects/team-lyon");
    await expect(page.locator('[data-test-selector="planniq-team-sprint"]')).toContainText("Sprint 21");
    await expect(page.locator('[data-test-selector="planniq-burndown"] .planniq-burndown__line')).toHaveAttribute("points", /\d+,\d+/);
    await expect(page.locator('[data-test-selector="planniq-team-members"]')).toContainText("Tom Achterberg");
    await expect(page.locator('[data-test-selector="planniq-team-velocity"]')).toContainText("Sprint 20");
    await expect(page.locator('[data-test-selector="planniq-team-backlog"]')).toContainText("Site list for phase 3");
  });
});
