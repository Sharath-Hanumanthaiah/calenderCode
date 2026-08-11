import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupAuthenticatedSession, setupTaskCrudScenario } from "../../helpers/mock-api.js";

test("User deletes only one occurrence of a recurring task", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "recurring_task_delete_single_occurrence",
    testTitle: testInfo.title,
  });

  const initialTasks = [
    { id: "ts-1", task_title: "Team Sync", start_date: "2026-06-11", due_date: "2026-06-11", priority: "P2", remarks: "selected", effort: "low", status: "pending", recurrence_group_id: "team-1" },
    { id: "ts-2", task_title: "Team Sync", start_date: "2026-06-18", due_date: "2026-06-18", priority: "P2", remarks: "next", effort: "low", status: "pending", recurrence_group_id: "team-1" },
    { id: "ts-3", task_title: "Team Sync", start_date: "2026-06-25", due_date: "2026-06-25", priority: "P2", remarks: "later", effort: "low", status: "pending", recurrence_group_id: "team-1" }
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
    await page.getByLabel(/This occurrence only/i).nth(1).check();
    await page.getByRole("button", { name: "Delete occurrence" }).click();
  });

  await recorder.step("verify later occurrences remain", async () => {
    await expect(page.getByText("Team Sync")).toHaveCount(2);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:recurring_task_delete_single_occurrence");
  await recorder.save(testInfo);
});
