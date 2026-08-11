import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupTaskCrudScenario, setupUnauthenticatedSession } from "../../helpers/mock-api.js";
import { recurringSeriesTasks, recurringEntireSeriesUpdatedTasks } from "../../mock/mock-data.js";

test("User updates the entire recurring task series", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "update_recurring_task_entire_series",
    testTitle: "User updates the entire recurring task series",
  });

  await recorder.step("setup recurring series update", async () => {
    await setupUnauthenticatedSession(page);
    await setupTaskCrudScenario(page, {
      initialTasks: recurringSeriesTasks,
      updatedSeriesTasks: recurringEntireSeriesUpdatedTasks,
    });
  });

  await recorder.step("open recurring task edit modal", async () => {
    await page.goto("/task");
    await page.getByRole("button", { name: /Recurring Daily Standup/ }).first().click();
    await expect(page.getByRole("heading", { name: "Edit task" })).toBeVisible();
  });

  await recorder.step("apply changes to entire series", async () => {
    await page.getByRole("radio", { name: /Entire series/i }).first().check();
    await page.getByRole("button", { name: /Select priority/i }).click();
    await page.getByRole("option", { name: "P1 (High)" }).click();
    await page.getByRole("button", { name: "Save" }).click();
  });

  await recorder.step("verify future occurrences updated consistently", async () => {
    await expect(page.getByText("High Priority")).toBeVisible();
    await expect(page.getByText("Recurring Daily Standup")).toBeVisible();
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:update_recurring_task_entire_series");
  await recorder.save(testInfo);
});
