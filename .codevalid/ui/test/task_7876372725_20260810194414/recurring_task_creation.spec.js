import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupTaskCrudScenario, setupUnauthenticatedSession } from "../../helpers/mock-api.js";
import { recurringCreateMaster, recurringSeriesTasks } from "../../mock/mock-data.js";

test("User creates a recurring task with recurrence pattern", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "recurring_task_creation",
    testTitle: "User creates a recurring task with recurrence pattern",
  });

  await recorder.step("setup recurring create scenario", async () => {
    await setupUnauthenticatedSession(page);
    await setupTaskCrudScenario(page, {
      initialTasks: [],
      createResultTasks: recurringSeriesTasks,
    });
  });

  await recorder.step("open create modal", async () => {
    await page.goto("/task");
    await page.getByRole("button", { name: "New task" }).click();
    await expect(page.getByRole("heading", { name: "Create task" })).toBeVisible();
  });

  await recorder.step("fill recurring task form", async () => {
    const modal = page.locator("div[role='dialog'], .fixed.inset-0.z-50").last();
    await modal.locator("input").first().fill(recurringCreateMaster.task_title);
    await modal.locator("textarea").fill(recurringCreateMaster.description);
    await modal.getByRole("button", { name: /Select start date/i }).click();
    await page.getByRole("gridcell", { name: /15/i }).click();
    await modal.getByRole("button", { name: /Select due date/i }).click();
    await page.getByRole("gridcell", { name: /15/i }).click();
    await modal.getByRole("checkbox", { name: /Recurring task/i }).check();
    await modal.getByRole("button", { name: /^Daily$/i }).click();
    await page.getByRole("option", { name: "Daily" }).click();
    await modal.getByRole("button", { name: /On date/i }).click();
    await page.getByRole("option", { name: "After number of occurrences" }).click();
    await modal.locator("input[type='number']").nth(1).fill("3");
  });

  await recorder.step("save recurring task", async () => {
    await page.getByRole("button", { name: "Create" }).click();
  });

  await recorder.step("verify recurring series is shown", async () => {
    await expect(page.getByText(recurringSeriesTasks[0].task_title)).toBeVisible();
    await expect(page.getByText(recurringSeriesTasks[1].task_title)).toBeVisible();
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:recurring_task_creation");
  await recorder.save(testInfo);
});
