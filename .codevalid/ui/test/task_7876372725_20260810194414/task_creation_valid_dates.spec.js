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
    const modal = page.locator(".fixed.inset-0.z-50").last();
    await modal.locator("input").first().fill("Launch Planning Task");
    await modal.locator("textarea").fill("Prepare launch plan details.");
    // Pick start date — button shows placeholder "Select start date" when not set
    await modal.getByRole("button", { name: "Select start date" }).click();
    await page.getByRole("gridcell", { name: "14" }).first().click();
    // Pick due date — button shows placeholder "Select due date" when not set
    await modal.getByRole("button", { name: "Select due date" }).click();
    await page.getByRole("gridcell", { name: "16" }).first().click();
    // Select priority (nth(0) among comboboxes in modal)
    await modal.getByRole("combobox").nth(0).click();
    await page.getByRole("option", { name: "P1 (High)" }).click();
    // Select status (nth(1))
    await modal.getByRole("combobox").nth(1).click();
    await page.getByRole("option", { name: /Pending/i }).click();
    // Select effort (nth(2))
    await modal.getByRole("combobox").nth(2).click();
    await page.getByRole("option").filter({ hasText: /Medium/i }).click();
    await modal.locator("input").nth(1).fill("Need approval before Friday.");
  });

  await recorder.step("save task and verify calendar and list", async () => {
    await page.getByRole("button", { name: "Create" }).click();
    await expect(page.getByText("Launch Planning Task")).toHaveCount(2);
    await expect(page.getByRole("alert")).toHaveCount(0);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:task_creation_valid_dates");
  await recorder.save(testInfo);
});
