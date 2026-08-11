import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupAuthenticatedSession, setupTaskCrudScenario } from "../../helpers/mock-api.js";

test("User deletes a recurring task for the entire series", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "recurring_task_delete_series",
    testTitle: testInfo.title,
  });

  const initialTasks = [
    { id: "mr-0", task_title: "Monthly Report", start_date: "2026-08-07", due_date: "2026-08-07", priority: "P2", remarks: "past", effort: "medium", status: "pending", recurrence_group_id: "monthly-1" },
    { id: "mr-1", task_title: "Monthly Report", start_date: "2026-08-12", due_date: "2026-08-12", priority: "P2", remarks: "current", effort: "medium", status: "pending", recurrence_group_id: "monthly-1" },
    { id: "mr-2", task_title: "Monthly Report", start_date: "2026-08-19", due_date: "2026-08-19", priority: "P2", remarks: "future", effort: "medium", status: "pending", recurrence_group_id: "monthly-1" }
  ];

  const deletedSeriesTasks = [initialTasks[0]];

  await recorder.step("seed recurring series delete scenario", async () => {
    await setupAuthenticatedSession(page);
    await setupTaskCrudScenario(page, { initialTasks, deletedSeriesTasks });
  });

  await recorder.step("open recurring task", async () => {
    await page.goto("/task");
    await page.getByRole("button", { name: /Monthly Report/i }).nth(0).click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
  });

  await recorder.step("delete entire series", async () => {
    // In "Delete recurring task" section, pick "Entire series" (second radio = index 1)
    await page.getByText("Delete recurring task", { exact: true }).locator("..").locator("input[type='radio']").nth(1).check();
    await page.getByRole("button", { name: "Delete series" }).click();
  });

  await recorder.step("verify future/current series removed and past remains", async () => {
    // 1 remaining task (Aug 7 past) appears in both sidebar and calendar = count 2
    await expect(page.getByText("Monthly Report")).toHaveCount(2);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:recurring_task_delete_series");
  await recorder.save(testInfo);
});
