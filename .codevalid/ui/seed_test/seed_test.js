import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../helpers/execution-recorder.js";

test("seed test: app loads and main page is reachable", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "seed_001",
    testTitle: "App loads and main page is reachable",
  });

  await recorder.step("Navigate to app root", async () => {
    await page.goto("/");
  });

  await recorder.step("Wait for page title to be Task Calendar", async () => {
    await expect(page).toHaveTitle("Task Calendar");
  });

  await recorder.step("Assert Tasks heading is visible", async () => {
    const heading = page.locator("h1", { hasText: "Tasks" });
    await expect(heading).toBeVisible();
  });

  await recorder.step("Assert New task button is visible", async () => {
    const newTaskBtn = page.locator("button", { hasText: "New task" });
    await expect(newTaskBtn).toBeVisible();
  });

  await recorder.save(testInfo);
});
