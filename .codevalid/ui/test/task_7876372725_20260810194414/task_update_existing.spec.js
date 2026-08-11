import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupTaskCrudScenario, setupUnauthenticatedSession } from "../../helpers/mock-api.js";
import { existingTask, updatedTaskSingle, formatTaskListDate } from "../../mock/mock-data.js";

test("User updates an existing task’s details", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "task_update_existing",
    testTitle: "User updates an existing task’s details",
  });

  await recorder.step("setup editable task", async () => {
    await setupUnauthenticatedSession(page);
    await setupTaskCrudScenario(page, {
      initialTasks: [existingTask],
      updatedTask: updatedTaskSingle,
    });
  });

  await recorder.step("open page and existing task", async () => {
    await page.goto("/task");
    await expect(page.getByText(existingTask.task_title)).toBeVisible();
    await page.getByRole("button", { name: new RegExp(existingTask.task_title) }).first().click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
  });

  await recorder.step("change title and save", async () => {
    const modal = page.locator("div[role='dialog'], .fixed.inset-0.z-50").last();
    await modal.locator("input").first().fill(updatedTaskSingle.task_title);
    await modal.getByRole("button", { name: "Save" }).click();
  });

  await recorder.step("verify updated task reflects across views", async () => {
    await expect(page.getByText(updatedTaskSingle.task_title)).toBeVisible();
    await expect(page.getByText(formatTaskListDate(updatedTaskSingle.start_date))).toBeVisible();
    await expect(page.getByText(existingTask.task_title)).not.toBeVisible();
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:task_update_existing");
  await recorder.save(testInfo);
});
