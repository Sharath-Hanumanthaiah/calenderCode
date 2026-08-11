import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupTaskCrudScenario, setupUnauthenticatedSession } from "../../helpers/mock-api.js";
import { recurringSeriesTasks } from "../../mock/mock-data.js";

test("User deletes the entire recurring task series", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "delete_recurring_task_entire_series",
    testTitle: "User deletes the entire recurring task series",
  });

  await recorder.step("setup recurring series-delete scenario", async () => {
    await setupUnauthenticatedSession(page);
    await setupTaskCrudScenario(page, {
      initialTasks: recurringSeriesTasks,
      deletedSeriesTasks: [],
    });
  });

  await recorder.step("open recurring task", async () => {
    await page.goto("/task");
    await page.getByRole("button", { name: /Recurring Daily Standup/ }).first().click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
  });

  await recorder.step("delete entire series", async () => {
    // In "Delete recurring task" section, pick "Entire series" (second radio = index 1)
    await page.getByText("Delete recurring task", { exact: true }).locator("..").locator("input[type='radio']").nth(1).check();
    await page.getByRole("button", { name: "Delete series" }).click();
  });

  await recorder.step("verify future instances removed", async () => {
    await expect(page.getByText("Recurring Daily Standup")).toHaveCount(0);
    await expect(page.getByText("No upcoming tasks in this month.")).toBeVisible();
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:delete_recurring_task_entire_series");
  await recorder.save(testInfo);
});
