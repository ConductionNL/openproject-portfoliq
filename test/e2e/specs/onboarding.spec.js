// The scenario of the change onboarding (spec op-onboarding): a new person gets the welcome and the tour; Skip ends
// the tour and it does not show again. The test makes a throwaway person on the dev instance with a random password
// and signs in as them; the e2e cleanup removes them. On the demo data (PLANNIQ_E2E_DEMO=1).
const { test, expect } = require("@playwright/test");
const crypto = require("crypto");

const STAMP = Date.now().toString(36);
const LOGIN = `e2e-newcomer-${STAMP}`;
const PASSWORD = `${crypto.randomBytes(18).toString("base64url")}aA1!`;
const API = { "X-Requested-With": "XMLHttpRequest", "Content-Type": "application/json" };

test.describe.serial("Onboarding", () => {
  test.skip(process.env.PLANNIQ_E2E_DEMO !== "1", "set PLANNIQ_E2E_DEMO=1 on an instance seeded with planniq:demo");

  test("Skip the tour: a new person takes the tour, skips it, and it does not show again", async ({ page, browser }) => {
    const made = await page.request.post("/api/v3/users", { headers: API,
      data: JSON.stringify({ login: LOGIN, firstName: "Lena", lastName: `Newcomer ${STAMP}`, email: `${LOGIN}@example.org`, password: PASSWORD, status: "active", language: "en" }) });
    expect(made.status()).toBe(201);

    const context = await browser.newContext({ storageState: { cookies: [], origins: [] } });
    const lena = await context.newPage();
    await lena.goto("/login");
    await lena.locator("#username").last().fill(LOGIN);
    await lena.locator("#password").last().fill(PASSWORD);
    await lena.locator("#password").last().press("Enter");
    await lena.waitForURL((u) => !u.pathname.startsWith("/login"));
    await lena.goto("/");

    const welcome = lena.locator('[data-test-selector="planniq-welcome"]');
    await expect(welcome).toContainText("Welcome, Lena.");
    await expect(lena.locator('[data-test-selector="planniq-onboarding-checklist"]')).toContainText("0 of 5 done");
    await expect(lena.locator(".onboarding-modal")).toHaveCount(0);

    await welcome.getByRole("button", { name: "Take the tour" }).click();
    const tour = lena.locator('[data-test-selector="planniq-tour"]');
    await expect(tour).toContainText("Tip 1 of 5");
    await expect(lena.locator(".planniq-tour-target").first()).toBeVisible();
    await tour.getByRole("button", { name: "Next" }).click();
    await expect(tour).toContainText("Tip 2 of 5");
    await tour.getByRole("button", { name: "Back" }).click();
    await expect(tour).toContainText("Tip 1 of 5");

    await tour.getByRole("button", { name: "Skip tour" }).click();
    await expect(lena.locator('[data-test-selector="planniq-tour"]')).toHaveCount(0);
    await expect(lena.locator('[data-test-selector="planniq-welcome"]')).toHaveCount(0);
    for (const path of ["/", "/projects", "/my/account"]) {
      await lena.goto(path);
      await expect(lena.locator('[data-test-selector="planniq-tour"]')).toHaveCount(0);
    }
    await context.close();
  });
});
