// Signs in once as the administrator through the real form and keeps the session in .auth/admin.json.
const fs = require("fs");
const path = require("path");
const { chromium } = require("@playwright/test");

module.exports = async (config) => {
  const { baseURL } = config.projects[0].use;
  const user = process.env.PLANNIQ_E2E_USER || "admin";
  const password = process.env.PLANNIQ_E2E_PASSWORD;
  if (!password) throw new Error("Set PLANNIQ_E2E_PASSWORD to the administrator's password.");

  const auth = path.join(__dirname, "..", ".auth");
  fs.mkdirSync(auth, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ baseURL });
  await page.goto("/login");
  await page.fill("#username", user);
  await page.fill("#password", password);
  await Promise.all([page.waitForLoadState("load"), page.press("#password", "Enter")]);
  if (new URL(page.url()).pathname === "/login") throw new Error(`Cannot sign in as ${user}.`);
  await page.context().storageState({ path: path.join(auth, "admin.json") });
  await browser.close();
};
