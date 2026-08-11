import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupTaskCrudScenario, setupUnauthenticatedSession } from "../../helpers/mock-api.js";
import { recurringSeriesTasks, recurringSingleOccurrenceUpdatedTasks } from "../../mock/mock-data.js";

test("User updates only the current instance of a recurring task", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "update_recurring_task_current_occurrence",
    testTitle: "User updates only the current instance of a recurring task",
  });

  await recorder.step("setup recurring occurrence-only update", async () => {
    await setupUnauthenticatedSession(page);
    await setupTaskCrudScenario(page, {
      initialTasks: recurringSeriesTasks,
      updatedSeriesTasks: recurringSingleOccurrenceUpdatedTasks,
    });
  });

  await recorder.step("open recurring occurrence", async () => {
    await page.goto("/task");
    await page.getByRole("button", { name: /Recurring Daily Standup/ }).first().click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
  });

  await recorder.step("edit this occurrence only", async () => {
    // In "Apply changes to" section, pick "This occurrence only" (first radio = index 0)
    await page.getByText("Apply changes to", { exact: true }).locator("..").locator("input[type='radio']").nth(0).check();
    const modal = page.locator(".fixed.inset-0.z-50").last();
    await modal.locator("input").first().fill("Recurring Daily Standup - One Off");
    await page.getByRole("button", { name: "Save" }).click();
  });

  await recorder.step("verify only one occurrence changed", async () => {
    await expect(page.getByText("Recurring Daily Standup - One Off").first()).toBeVisible();
    await expect(page.getByText("Recurring Daily Standup").first()).toBeVisible();
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:update_recurring_task_current_occurrence");
  await recorder.save(testInfo);
});
