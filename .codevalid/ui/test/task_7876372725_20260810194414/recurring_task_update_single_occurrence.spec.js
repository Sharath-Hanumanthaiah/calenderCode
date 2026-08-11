import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupAuthenticatedSession, setupTaskCrudScenario } from "../../helpers/mock-api.js";

test("User updates a recurring task for only the current occurrence", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "recurring_task_update_single_occurrence",
    testTitle: testInfo.title,
  });

  const initialTasks = [
    { id: "wm-1", task_title: "Weekly Meeting", start_date: "2026-06-10", due_date: "2026-06-10", priority: "P2", remarks: "selected", effort: "low", status: "pending", recurrence_group_id: "weekly-2" },
    { id: "wm-2", task_title: "Weekly Meeting", start_date: "2026-06-17", due_date: "2026-06-17", priority: "P2", remarks: "next", effort: "low", status: "pending", recurrence_group_id: "weekly-2" },
    { id: "wm-3", task_title: "Weekly Meeting", start_date: "2026-06-24", due_date: "2026-06-24", priority: "P2", remarks: "later", effort: "low", status: "pending", recurrence_group_id: "weekly-2" }
  ];

  const updatedTask = {
    ...initialTasks[0],
    task_title: "June 10 Special Meeting",
  };

  await recorder.step("seed recurring single occurrence update scenario", async () => {
    await setupAuthenticatedSession(page);
    await setupTaskCrudScenario(page, { initialTasks, updatedTask });
  });

  await recorder.step("open selected occurrence", async () => {
    await page.goto("/task");
    await page.getByRole("button", { name: /Weekly Meeting/i }).first().click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
  });

  await recorder.step("apply update to current occurrence only", async () => {
    await page.locator('input').nth(0).fill("June 10 Special Meeting");
    await page.getByLabel(/This occurrence only/i).first().check();
    await page.getByRole("button", { name: "Save" }).click();
  });

  await recorder.step("verify one occurrence changed and later ones unchanged", async () => {
    await expect(page.getByText("June 10 Special Meeting")).toBeVisible();
    await expect(page.getByText("Weekly Meeting")).toHaveCount(2);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:recurring_task_update_single_occurrence");
  await recorder.save(testInfo);
});
