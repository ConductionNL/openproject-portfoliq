// The scenarios of the change trains-and-pi (specs op-release-train, op-pi-planning and the EC planner and sprint
// change): a train's page, PI planning with load, objectives, dependencies, ROAM and the vote, the PI planner, and
// a sprint change that only changes the sprint after the RTE approves it. On the demo data (PLANNIQ_E2E_DEMO=1,
// with rake planniq:demo_pi). The sprint changes it makes are undone by the opposite change.
const { test, expect } = require("@playwright/test");

test.describe.serial("Trains and PI", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test("Open a release train: its teams and PI objectives show, and its menu has a PI planner", async ({ page }) => {
    await page.goto("/projects/workplace-art");
    const teams = page.locator('[data-test-selector="planniq-train-teams"]');
    await expect(teams).toContainText("Team Lyon");
    await expect(teams).toContainText("Team Core");
    await expect(page.locator('[data-test-selector="planniq-train-objectives"]')).toContainText("Release 16.5 with single sign-on");
    await expect(page.locator('[data-test-selector="planniq-train-features"]')).toContainText("Mail archive");
    await expect(page.locator("#main-menu").getByRole("link", { name: "PI planner" })).toBeVisible();
  });

  test("PI planning: load against capacity, a late dependency and the ROAM board", async ({ page }) => {
    await page.goto("/projects/workplace-art/planniq/pi");
    const grid = page.locator('[data-test-selector="planniq-pi-grid"]');
    await expect(grid.locator(".planniq-pi__load").first()).toHaveText(/\d+ of \d+/);
    await expect(grid.locator(".planniq-pi__load.planniq-load--over").first()).toBeVisible();
    await expect(grid).toContainText("Quick filters on agile boards");
    const late = page.locator('[data-test-selector="planniq-dependency"]', { hasText: "Phase 3 site list" });
    await expect(late).toContainText("Late");
    const roam = page.locator('[data-test-selector="planniq-pi-roam"]');
    for (const column of ["Resolved", "Owned", "Accepted", "Mitigated"]) await expect(roam).toContainText(column);
  });

  test("Vote confidence: a vote of 4 counts in the train's confidence", async ({ page }) => {
    await page.goto("/projects/workplace-art/planniq/pi");
    const vote = page.locator('[data-test-selector="planniq-pi-vote"]');
    await vote.getByLabel("4").check();
    await vote.getByRole("button", { name: "Vote" }).click();
    await expect(page.getByText("Your vote of 4 counts in the train's confidence.").first()).toBeVisible();
    await expect(page.locator('[data-test-selector="planniq-pi-vote"] input[value="4"]')).toBeChecked();
    await expect(page.locator('[data-test-selector="planniq-pi-vote"] .planniq-home__big')).toContainText("votes");
  });

  test("The PI planner shows every team's sprints at their own dates", async ({ page }) => {
    await page.goto("/projects/workplace-art/planniq/pi?tab=planner");
    const lyon = page.locator('[data-test-selector="planniq-planner-row"]', { hasText: "Team Lyon" });
    await expect(lyon.locator(".planniq-timeline__frame--sprint", { hasText: "Sprint 21" })).toBeVisible();
  });

  test("A sprint change shows its impact and changes the sprint only when the RTE approves", async ({ page }) => {
    await page.goto("/projects/corporate-services-art/planniq/pi?tab=changes");
    const sc5 = page.locator('[data-test-selector="planniq-sprint-change"]', { hasText: "Extend Sprint 3 of Data platform" });
    await expect(sc5).toContainText("Late for Grant statistics from the data platform");
    await expect(sc5).toContainText("Waits for the RTE");

    const ask = async (kind, days) => {
      const form = page.locator('[data-test-selector="planniq-new-change"]');
      await form.locator("#change-sprint").selectOption({ label: "Data platform, Sprint 2" });
      await form.locator("#change-kind").selectOption(kind);
      await form.locator("#change-days").fill(String(days));
      await form.getByRole("button", { name: "Ask" }).click();
      await expect(page.getByText("The change to Sprint 2 waits for the release train engineer.").first()).toBeVisible();
    };
    const sprint2 = async () => {
      // The dates in OpenProject's own list of sprints.
      const res = await page.request.get("/projects/data-platform/backlogs/sprints?classic=1");
      const m = (await res.text()).match(/Sprint 2\s*<\/div>[\s\S]*?start_date[^>]*>\s*([^<]+?)\s*<\/div>[\s\S]*?finish_date[^>]*>\s*([^<]+?)\s*</);
      return m && `${m[1]} ${m[2]}`;
    };
    const before = await sprint2();

    await ask("extend", 1);
    const asked = page.locator('[data-test-selector="planniq-sprint-change"]', { hasText: "Extend Sprint 2 of Data platform" }).first();
    await expect(asked).toContainText("Waits for the RTE");
    expect(await sprint2()).toBe(before);
    await asked.getByRole("button", { name: "Approve change" }).click();
    await expect(page.getByText("Approved: the sprint has its new dates.").first()).toBeVisible();
    expect(await sprint2()).not.toBe(before);

    await ask("shorten", 1);
    await page.locator('[data-test-selector="planniq-sprint-change"]', { hasText: "Shorten Sprint 2 of Data platform" }).first()
      .getByRole("button", { name: "Approve change" }).click();
    await expect(page.getByText("Approved: the sprint has its new dates.").first()).toBeVisible();
    expect(await sprint2()).toBe(before);
  });

  test("The portfolio kanban shows the epics across trains in a lane per portfolio", async ({ page }) => {
    await page.goto("/planniq/portfolios?tab=kanban");
    const board = page.locator('[data-test-selector="planniq-portfolio-kanban"]');
    await expect(board.locator('[data-test-selector="planniq-lane"]').first()).toBeVisible();
    await expect(board.locator('[data-test-selector="planniq-column"]').first()).toBeVisible();
  });
});
