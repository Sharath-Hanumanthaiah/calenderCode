import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupAuthenticatedSession, setupTaskCrudScenario } from "../../helpers/mock-api.js";

test("User updates an existing task with valid changes", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "task_update_valid_changes",
    testTitle: testInfo.title,
  });

  const initialTasks = [
    {
      id: "task-old-1",
      task_title: "Old Task",
      description: "Original description.",
      start_date: "2026-06-10",
      due_date: "2026-06-11",
      priority: "P2",
      remarks: "Original remarks.",
      effort: "medium",
      status: "pending",
      recurrence_group_id: null,
    },
  ];

  const updatedTask = {
    ...initialTasks[0],
    task_title: "Updated Task",
    due_date: "2026-06-13",
  };

  await recorder.step("seed task update scenario", async () => {
    await setupAuthenticatedSession(page);
    await setupTaskCrudScenario(page, {
      initialTasks,
      updatedTask,
    });
  });

  await recorder.step("open page and existing task", async () => {
    await page.goto("/task");
    await expect(page.getByText("Old Task")).toBeVisible();
    await page.getByRole("button", { name: /Old Task/i }).click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
  });

  await recorder.step("update title and save", async () => {
    await page.locator('input').nth(0).fill("Updated Task");
    await page.getByRole("button", { name: /Select due date|Pick a date/i }).nth(1).click();
    await page.getByRole("gridcell", { name: "13" }).first().click();
    await page.getByRole("button", { name: "Save" }).click();
  });

  await recorder.step("verify both views show updated task", async () => {
    await expect(page.getByText("Updated Task")).toHaveCount(2);
    await expect(page.getByText("Old Task")).toHaveCount(0);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:task_update_valid_changes");
  await recorder.save(testInfo);
});
