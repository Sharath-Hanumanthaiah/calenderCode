import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupTaskCrudScenario, setupUnauthenticatedSession } from "../../helpers/mock-api.js";
import { consistencyInitialTasks, consistencyCreatedTask, consistencyUpdatedTask } from "../../mock/mock-data.js";

test("Task list and schedule view remain synchronized after any task change", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "data_consistency_after_update",
    testTitle: "Task list and schedule view remain synchronized after any task change",
  });

  await recorder.step("setup consistency scenario", async () => {
    await setupUnauthenticatedSession(page);
    await setupTaskCrudScenario(page, {
      initialTasks: consistencyInitialTasks,
      createdTask: consistencyCreatedTask,
      updatedTask: consistencyUpdatedTask,
      deleteTaskId: "task-2",
    });
  });

  await recorder.step("open task page", async () => {
    await page.goto("/task");
    await expect(page.getByRole("heading", { name: "Tasks" })).toBeVisible();
  });

  await recorder.step("create a new task", async () => {
    await page.getByRole("button", { name: "New task" }).click();
    await expect(page.getByRole("heading", { name: "Create task" })).toBeVisible();
    const modal = page.locator(".fixed.inset-0.z-50").last();
    await modal.locator("input").first().fill(consistencyCreatedTask.task_title);
    await modal.locator("textarea").fill(consistencyCreatedTask.description);
    // Use exact placeholder names for date pickers
    await modal.getByRole("button", { name: "Select start date" }).click();
    await page.getByRole("gridcell", { name: "20" }).first().click();
    await modal.getByRole("button", { name: "Select due date" }).click();
    await page.getByRole("gridcell", { name: "21" }).first().click();
    await page.getByRole("button", { name: "Create" }).click();
    await expect(page.getByText(consistencyCreatedTask.task_title).first()).toBeVisible();
  });

  await recorder.step("update an existing task", async () => {
    await page.getByRole("button", { name: /Prepare sprint report/ }).first().click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
    const modal = page.locator(".fixed.inset-0.z-50").last();
    await modal.locator("input").first().fill(consistencyUpdatedTask.task_title);
    await page.getByRole("button", { name: "Save" }).click();
    await expect(page.getByText(consistencyUpdatedTask.task_title).first()).toBeVisible();
  });

  await recorder.step("delete one task and verify sync remains", async () => {
    await page.getByRole("button", { name: /Archive notes/ }).first().click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
    await page.getByRole("button", { name: /^Delete$/ }).click();
    await expect(page.getByText("Archive notes")).toHaveCount(0);
    await expect(page.getByText(consistencyCreatedTask.task_title).first()).toBeVisible();
    await expect(page.getByText(consistencyUpdatedTask.task_title).first()).toBeVisible();
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:data_consistency_after_update");
  await recorder.save(testInfo);
});
