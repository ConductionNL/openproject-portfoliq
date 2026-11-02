// The scenarios of the change home (specs op-home, op-role-screens): Home is the person's grid of widgets that moves,
// resizes and removes, with Add widget and Simple mode; My page is the profile. Each test starts from the start of
// the person's role and the suite leaves it there.
const { test, expect } = require("@playwright/test");

const keys = (page) => page.locator('[data-test-selector="planniq-widgets"] > [data-widget-key]').evaluateAll((list) => list.map((w) => w.dataset.widgetKey));

async function openAdd(page) {
  const add = page.locator('[data-test-selector="planniq-add-widget"]');
  if (!(await add.evaluate((d) => d.open))) await add.locator("summary").click();
}

async function reset(page) {
  await page.goto("/");
  await openAdd(page);
  await Promise.all([
    page.waitForResponse((r) => r.url().endsWith("/planniq/home/reset")),
    page.getByRole("button", { name: "Back to the start of my role" }).click(),
  ]);
  await page.goto("/");
}

// The layout reaches the server after a change; wait for that save before reloading.
const saved = (page) => page.waitForResponse((r) => r.url().endsWith("/planniq/home/layout") && r.request().method() === "PUT");

test.describe.serial("Home", () => {
  test.beforeEach(async ({ page }) => reset(page));
  test.afterAll(async ({ browser }) => {
    const page = await browser.newPage({ storageState: ".auth/admin.json" });
    await reset(page);
    await page.close();
  });

  test("Move a widget: Due this week above My open work stays above after a reload", async ({ page }) => {
    const before = await keys(page);
    expect(before.indexOf("due_week")).toBeGreaterThan(before.indexOf("assigned"));
    const handle = page.locator('[data-widget-key="due_week"] [data-widget-handle]');
    while ((await keys(page)).indexOf("due_week") > (await keys(page)).indexOf("assigned")) {
      const save = saved(page);
      await handle.focus();
      await page.keyboard.press("ArrowUp");
      await save;
    }
    await page.reload();
    const after = await keys(page);
    expect(after.indexOf("due_week")).toBeLessThan(after.indexOf("assigned"));
  });

  test("A widget moves with the pointer by its handle", async ({ page }) => {
    const handle = page.locator('[data-widget-key="projects"] [data-widget-handle]');
    const first = page.locator('[data-test-selector="planniq-widgets"] > [data-widget-key]').first();
    const box = await first.boundingBox();
    const save = saved(page);
    await handle.hover();
    await page.mouse.down();
    await page.mouse.move(box.x + 30, box.y + 10, { steps: 8 });
    await page.mouse.up();
    await save;
    await page.reload();
    expect((await keys(page))[0]).toBe("projects");
  });

  test("Resize and remove are kept", async ({ page }) => {
    const widget = page.locator('[data-widget-key="assigned"]');
    const size = await widget.getAttribute("data-widget-size");
    let save = saved(page);
    // The buttons show when the pointer is on the widget, as on OpHome.
    await widget.hover();
    await widget.getByRole("button", { name: /^Resize/ }).click();
    await save;
    save = saved(page);
    await page.locator('[data-widget-key="time_week"]').hover();
    await page.locator('[data-widget-key="time_week"]').getByRole("button", { name: /^Remove/ }).click();
    await save;
    await page.reload();
    await expect(page.locator('[data-widget-key="assigned"]')).not.toHaveAttribute("data-widget-size", size);
    await expect(page.locator('[data-widget-key="time_week"]')).toHaveCount(0);
  });

  test("Add widget by category puts it on top", async ({ page }) => {
    await openAdd(page);
    await page.getByLabel(/Overdue work items/).check();
    await page.getByLabel(/Velocity/).check();
    await page.locator('[data-test-selector="planniq-add-widget"]').getByRole("button", { name: "Add widget" }).click();
    await expect.poll(async () => (await keys(page)).slice(0, 2).sort()).toEqual(["overdue", "velocity"]);
  });

  test("Switch to simple: work, hours and projects, and back", async ({ page }) => {
    await page.getByRole("button", { name: "Simplified mode" }).click();
    await expect.poll(() => keys(page)).toEqual(["assigned", "time_week", "projects"]);
    await expect(page.locator('[data-test-selector="planniq-add-widget"]')).toHaveCount(0);
    await page.getByRole("button", { name: "Show everything" }).click();
    await expect.poll(async () => (await keys(page)).length).toBeGreaterThan(3);
  });

  test("My page is the profile with roles, activity and the week", async ({ page }) => {
    await page.goto("/my/page");
    await expect(page.locator('[data-test-selector="planniq-profile"]')).toBeVisible();
    await expect(page.locator('[data-test-selector="planniq-profile-roles"]')).toContainText("Demo project");
    await expect(page.locator('[data-test-selector="planniq-profile-week"]')).toBeVisible();
  });

  test("The account menu's My page opens the profile", async ({ page }) => {
    await page.goto("/");
    const button = page.locator("#thematiq-account-button");
    test.skip((await button.count()) === 0, "the account menu is thematiq's");
    await button.click();
    await page.getByRole("link", { name: "My page" }).click();
    await expect(page.locator('[data-test-selector="planniq-profile"]')).toBeVisible();
  });
});
