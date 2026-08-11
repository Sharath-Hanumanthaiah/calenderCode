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
      start_date: "2026-08-11",
      due_date: "2026-08-12",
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
    due_date: "2026-08-13",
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
    await expect(page.getByText("Old Task").first()).toBeVisible();
    await page.getByRole("button", { name: /Old Task/i }).click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
  });

  await recorder.step("update title and save", async () => {
    const modal = page.locator(".fixed.inset-0.z-50").last();
    await modal.locator("input").first().fill("Updated Task");
    // Due date button currently shows a formatted date; navigate via label parent
    await modal.getByText("Due Date", { exact: true }).locator("..").locator("button").click();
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
