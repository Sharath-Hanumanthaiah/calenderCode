import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupAuthenticatedSession, setupTaskCrudScenario } from "../../helpers/mock-api.js";

test("User updates a recurring task for only the current occurrence", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "recurring_task_update_single_occurrence",
    testTitle: testInfo.title,
  });

  const initialTasks = [
    { id: "wm-1", task_title: "Weekly Meeting", start_date: "2026-08-11", due_date: "2026-08-11", priority: "P2", remarks: "selected", effort: "low", status: "pending", recurrence_group_id: "weekly-2" },
    { id: "wm-2", task_title: "Weekly Meeting", start_date: "2026-08-18", due_date: "2026-08-18", priority: "P2", remarks: "next", effort: "low", status: "pending", recurrence_group_id: "weekly-2" },
    { id: "wm-3", task_title: "Weekly Meeting", start_date: "2026-08-25", due_date: "2026-08-25", priority: "P2", remarks: "later", effort: "low", status: "pending", recurrence_group_id: "weekly-2" }
  ];

  const updatedTask = {
    ...initialTasks[0],
    task_title: "Aug 11 Special Meeting",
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
    await page.locator('input').nth(0).fill("Aug 11 Special Meeting");
    // In "Apply changes to" section, pick "This occurrence only" (first radio = index 0)
    await page.getByText("Apply changes to", { exact: true }).locator("..").locator("input[type='radio']").nth(0).check();
    await page.getByRole("button", { name: "Save" }).click();
  });

  await recorder.step("verify one occurrence changed and later ones unchanged", async () => {
    await expect(page.getByText("Aug 11 Special Meeting").first()).toBeVisible();
    // 2 unchanged "Weekly Meeting" tasks each appear in sidebar and calendar = count 4
    await expect(page.getByText("Weekly Meeting")).toHaveCount(4);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:recurring_task_update_single_occurrence");
  await recorder.save(testInfo);
});
