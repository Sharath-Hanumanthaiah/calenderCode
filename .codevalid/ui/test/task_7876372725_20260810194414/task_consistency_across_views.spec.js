import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupAuthenticatedSession, setupTaskCrudScenario } from "../../helpers/mock-api.js";

test("Changes to a task are consistently reflected in both calendar and task list", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "task_consistency_across_views",
    testTitle: testInfo.title,
  });

  const initialTasks = [
    {
      id: "task-sync-1",
      task_title: "Consistency Task",
      description: "Check sync.",
      start_date: "2026-06-10",
      due_date: "2026-06-10",
      priority: "P3",
      remarks: "Low to high.",
      effort: "medium",
      status: "pending",
      recurrence_group_id: null,
    },
  ];

  const updatedTask = {
    ...initialTasks[0],
    priority: "P1",
  };

  await recorder.step("seed consistency scenario", async () => {
    await setupAuthenticatedSession(page);
    await setupTaskCrudScenario(page, { initialTasks, updatedTask });
  });

  await recorder.step("open task editor", async () => {
    await page.goto("/task");
    await expect(page.getByText("Consistency Task")).toHaveCount(2);
    await page.getByRole("button", { name: /Consistency Task/i }).click();
  });

  await recorder.step("change priority and save", async () => {
    await page.getByRole("button", { name: /Select priority/i }).click();
    await page.getByRole("option", { name: "P1 (High)" }).click();
    await page.getByRole("button", { name: "Save" }).click();
  });

  await recorder.step("verify task remains visible in both views after update", async () => {
    await expect(page.getByText("Consistency Task")).toHaveCount(2);
    await expect(page.getByText("High Priority")).toBeVisible();
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:task_consistency_across_views");
  await recorder.save(testInfo);
});
