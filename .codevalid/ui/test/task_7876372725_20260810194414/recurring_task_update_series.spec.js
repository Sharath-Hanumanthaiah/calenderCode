import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupAuthenticatedSession, setupTaskCrudScenario } from "../../helpers/mock-api.js";

test("User updates a recurring task for the entire series", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "recurring_task_update_series",
    testTitle: testInfo.title,
  });

  const initialTasks = [
    { id: "wm-1", task_title: "Weekly Meeting", start_date: "2026-08-11", due_date: "2026-08-11", priority: "P2", remarks: "week 1", effort: "low", status: "pending", recurrence_group_id: "weekly-1" },
    { id: "wm-2", task_title: "Weekly Meeting", start_date: "2026-08-18", due_date: "2026-08-18", priority: "P2", remarks: "week 2", effort: "low", status: "pending", recurrence_group_id: "weekly-1" },
    { id: "wm-3", task_title: "Weekly Meeting", start_date: "2026-08-25", due_date: "2026-08-25", priority: "P2", remarks: "week 3", effort: "low", status: "pending", recurrence_group_id: "weekly-1" }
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
    const modal = page.locator(".fixed.inset-0.z-50").last();
    await modal.locator("input").first().fill("Biweekly Meeting");
    // In "Apply changes to" section, pick "Entire series" (second radio = index 1)
    await page.getByText("Apply changes to", { exact: true }).locator("..").locator("input[type='radio']").nth(1).check();
    await page.getByRole("button", { name: "Save" }).click();
    // Wait for modal to close
    await expect(page.getByRole("heading", { name: "Edit task" })).not.toBeVisible();
  });

  await recorder.step("verify all future occurrences updated", async () => {
    // Wait for updated tasks to load — 3 tasks × 2 DOM nodes each = 6
    await expect(page.getByText("Biweekly Meeting")).toHaveCount(6);
    // Once new data is confirmed, old title should be gone
    await expect(page.getByText("Weekly Meeting", { exact: true })).toHaveCount(0);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:recurring_task_update_series");
  await recorder.save(testInfo);
});
