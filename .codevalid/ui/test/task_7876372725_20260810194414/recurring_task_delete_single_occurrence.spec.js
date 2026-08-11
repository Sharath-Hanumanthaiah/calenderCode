import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupAuthenticatedSession, setupTaskCrudScenario } from "../../helpers/mock-api.js";

test("User deletes only one occurrence of a recurring task", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "recurring_task_delete_single_occurrence",
    testTitle: testInfo.title,
  });

  const initialTasks = [
    { id: "ts-1", task_title: "Team Sync", start_date: "2026-08-11", due_date: "2026-08-11", priority: "P2", remarks: "selected", effort: "low", status: "pending", recurrence_group_id: "team-1" },
    { id: "ts-2", task_title: "Team Sync", start_date: "2026-08-18", due_date: "2026-08-18", priority: "P2", remarks: "next", effort: "low", status: "pending", recurrence_group_id: "team-1" },
    { id: "ts-3", task_title: "Team Sync", start_date: "2026-08-25", due_date: "2026-08-25", priority: "P2", remarks: "later", effort: "low", status: "pending", recurrence_group_id: "team-1" }
  ];

  const deletedSeriesTasks = [initialTasks[1], initialTasks[2]];

  await recorder.step("seed recurring occurrence delete scenario", async () => {
    await setupAuthenticatedSession(page);
    await setupTaskCrudScenario(page, { initialTasks, deletedSeriesTasks });
  });

  await recorder.step("open selected occurrence", async () => {
    await page.goto("/task");
    await page.getByRole("button", { name: /Team Sync/i }).first().click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
  });

  await recorder.step("delete only this occurrence", async () => {
    // In "Delete recurring task" section, pick "This occurrence only" (first radio = index 0)
    await page.getByText("Delete recurring task", { exact: true }).locator("..").locator("input[type='radio']").nth(0).check();
    await page.getByRole("button", { name: "Delete occurrence" }).click();
  });

  await recorder.step("verify later occurrences remain", async () => {
    // 2 remaining tasks each appear in sidebar and calendar = count 4
    await expect(page.getByText("Team Sync")).toHaveCount(4);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:recurring_task_delete_single_occurrence");
  await recorder.save(testInfo);
});
