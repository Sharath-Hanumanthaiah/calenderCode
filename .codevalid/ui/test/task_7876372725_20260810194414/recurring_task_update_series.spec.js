import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupAuthenticatedSession, setupTaskCrudScenario } from "../../helpers/mock-api.js";

test("User updates a recurring task for the entire series", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "recurring_task_update_series",
    testTitle: testInfo.title,
  });

  const initialTasks = [
    { id: "wm-1", task_title: "Weekly Meeting", start_date: "2026-06-08", due_date: "2026-06-08", priority: "P2", remarks: "week 1", effort: "low", status: "pending", recurrence_group_id: "weekly-1" },
    { id: "wm-2", task_title: "Weekly Meeting", start_date: "2026-06-15", due_date: "2026-06-15", priority: "P2", remarks: "week 2", effort: "low", status: "pending", recurrence_group_id: "weekly-1" },
    { id: "wm-3", task_title: "Weekly Meeting", start_date: "2026-06-22", due_date: "2026-06-22", priority: "P2", remarks: "week 3", effort: "low", status: "pending", recurrence_group_id: "weekly-1" }
  ];

  const updatedSeriesTasks = initialTasks.map((task) => ({
    ...task,
    task_title: "Biweekly Meeting",
  }));

  await recorder.step("seed recurring series update scenario", async () => {
    await setupAuthenticatedSession(page);
    await setupTaskCrudScenario(page, { initialTasks, updatedSeriesTasks });
  });

  await recorder.step("open recurring task editor", async () => {
    await page.goto("/task");
    await expect(page.getByText("Weekly Meeting").first()).toBeVisible();
    await page.getByRole("button", { name: /Weekly Meeting/i }).first().click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
  });

  await recorder.step("apply update to entire series", async () => {
    await page.locator('input').nth(0).fill("Biweekly Meeting");
    await page.getByLabel(/Entire series/i).check();
    await page.getByRole("button", { name: "Save" }).click();
  });

  await recorder.step("verify all future occurrences updated", async () => {
    await expect(page.getByText("Biweekly Meeting")).toHaveCount(3);
    await expect(page.getByText("Weekly Meeting")).toHaveCount(0);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:recurring_task_update_series");
  await recorder.save(testInfo);
});
