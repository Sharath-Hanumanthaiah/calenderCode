import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupTaskCrudScenario, setupUnauthenticatedSession } from "../../helpers/mock-api.js";
import { recurringSeriesTasks, recurringAfterSingleDeleteTasks } from "../../mock/mock-data.js";

test("User deletes only the current instance of a recurring task", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "delete_recurring_task_current_occurrence",
    testTitle: "User deletes only the current instance of a recurring task",
  });

  await recorder.step("setup recurring single-delete scenario", async () => {
    await setupUnauthenticatedSession(page);
    await setupTaskCrudScenario(page, {
      initialTasks: recurringSeriesTasks,
      deletedSeriesTasks: recurringAfterSingleDeleteTasks,
    });
  });

  await recorder.step("open recurring task", async () => {
    await page.goto("/task");
    await page.getByRole("button", { name: /Recurring Daily Standup/ }).first().click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
  });

  await recorder.step("delete this occurrence only", async () => {
    // In "Delete recurring task" section, pick "This occurrence only" (first radio = index 0)
    await page.getByText("Delete recurring task", { exact: true }).locator("..").locator("input[type='radio']").nth(0).check();
    await page.getByRole("button", { name: "Delete occurrence" }).click();
  });

  await recorder.step("verify other series items remain", async () => {
    await expect(page.getByText("Recurring Daily Standup").first()).toBeVisible();
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:delete_recurring_task_current_occurrence");
  await recorder.save(testInfo);
});
