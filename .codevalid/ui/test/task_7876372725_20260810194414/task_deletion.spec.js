import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupAuthenticatedSession, setupTaskCrudScenario } from "../../helpers/mock-api.js";

test("User deletes an existing task", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "task_deletion",
    testTitle: testInfo.title,
  });

  const initialTasks = [
    {
      id: "task-delete-1",
      task_title: "Task to Delete",
      description: "Delete me.",
      start_date: "2026-06-10",
      due_date: "2026-06-10",
      priority: "P3",
      remarks: "Temporary task.",
      effort: "low",
      status: "pending",
      recurrence_group_id: null,
    },
  ];

  await recorder.step("seed deletable task", async () => {
    await setupAuthenticatedSession(page);
    await setupTaskCrudScenario(page, {
      initialTasks,
      deleteTaskId: "task-delete-1",
    });
  });

  await recorder.step("open page and edit task", async () => {
    await page.goto("/task");
    await expect(page.getByText("Task to Delete")).toBeVisible();
    await page.getByRole("button", { name: /Task to Delete/i }).click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
  });

  await recorder.step("delete task", async () => {
    await page.getByRole("button", { name: "Delete" }).click();
  });

  await recorder.step("verify task removed from both views", async () => {
    await expect(page.getByText("Task to Delete")).toHaveCount(0);
    await expect(page.getByText("No pending tasks in this month.")).toBeVisible();
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:task_deletion");
  await recorder.save(testInfo);
});
