import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupAuthenticatedSession } from "../../helpers/mock-api.js";
import { setupMockRoutes } from "../../mock/mock-server.js";

test("User creates a task with valid start and due dates", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "task_creation_valid_dates",
    testTitle: testInfo.title,
  });

  await recorder.step("seed authenticated session and empty tasks", async () => {
    await setupAuthenticatedSession(page);
    await setupMockRoutes(page, { tasks: [] });
  });

  await recorder.step("open task page", async () => {
    await page.goto("/task");
    await expect(page.getByRole("heading", { name: "Tasks" })).toBeVisible();
    await expect(page.getByText("No pending tasks in this month.")).toBeVisible();
  });

  await recorder.step("open create task modal", async () => {
    await page.getByRole("button", { name: "New task" }).click();
    await expect(page.getByRole("heading", { name: "Create task" })).toBeVisible();
  });

  await recorder.step("fill valid task details", async () => {
    await page.locator('input').nth(0).fill("Launch Planning Task");
    await page.locator('textarea').fill("Prepare launch plan details.");
    await page.getByRole("button", { name: /Select start date|Pick a date/i }).nth(0).click();
    await page.getByRole("gridcell", { name: "10" }).first().click();
    await page.getByRole("button", { name: /Select due date|Pick a date/i }).nth(1).click();
    await page.getByRole("gridcell", { name: "12" }).first().click();
    await page.getByRole("button", { name: /Select priority/i }).click();
    await page.getByRole("option", { name: "P1 (High)" }).click();
    await page.getByRole("button", { name: /Select status/i }).click();
    await page.getByRole("option", { name: /Pending/i }).click();
    await page.getByRole("button", { name: /Select effort/i }).click();
    await page.getByRole("option").filter({ hasText: /Medium/i }).click();
    await page.locator('input').nth(1).fill("Need approval before Friday.");
  });

  await recorder.step("save task and verify calendar and list", async () => {
    await page.getByRole("button", { name: "Create" }).click();
    await expect(page.getByText("Launch Planning Task")).toHaveCount(2);
    await expect(page.getByRole("alert")).toHaveCount(0);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:task_creation_valid_dates");
  await recorder.save(testInfo);
});
