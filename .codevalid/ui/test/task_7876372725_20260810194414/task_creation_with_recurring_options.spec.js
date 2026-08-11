import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupAuthenticatedSession } from "../../helpers/mock-api.js";
import { setupMockRoutes } from "../../mock/mock-server.js";

test("New task can be created as recurring with recurrence pattern", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "task_creation_with_recurring_options",
    testTitle: testInfo.title,
  });

  await recorder.step("seed recurring create scenario", async () => {
    await setupAuthenticatedSession(page);
    await setupMockRoutes(page, { tasks: [] });
  });

  await recorder.step("open page and create modal", async () => {
    await page.goto("/task");
    await expect(page.getByRole("heading", { name: "Tasks" })).toBeVisible();
    await page.getByRole("button", { name: "New task" }).click();
    await expect(page.getByRole("heading", { name: "Create task" })).toBeVisible();
  });

  await recorder.step("fill recurring task details", async () => {
    const modal = page.locator(".fixed.inset-0.z-50").last();
    await modal.locator("input").first().fill("Weekly Planning");
    await modal.locator("textarea").fill("Recurring weekly planning task.");
    // Pick start date
    await modal.getByRole("button", { name: "Select start date" }).click();
    await page.getByRole("gridcell", { name: "14" }).first().click();
    // Pick due date
    await modal.getByRole("button", { name: "Select due date" }).click();
    await page.getByRole("gridcell", { name: "14" }).first().click();
    // Select priority (nth(0) among comboboxes)
    await modal.getByRole("combobox").nth(0).click();
    await page.getByRole("option", { name: "P2 (Medium)" }).click();
    // Select status (nth(1))
    await modal.getByRole("combobox").nth(1).click();
    await page.getByRole("option", { name: /Pending/i }).click();
    // Select effort (nth(2))
    await modal.getByRole("combobox").nth(2).click();
    await page.getByRole("option").filter({ hasText: /Medium/i }).click();
    await modal.locator("input").nth(1).fill("Repeat weekly.");
    // Enable recurring checkbox — reveals Frequency and EndType selects
    await modal.getByRole("checkbox", { name: /Recurring task/i }).check();
    // Frequency defaults to "Weekly" (nth(3)); keep it. Interval = 1.
    await modal.locator("input[type='number']").first().fill("1");
    // Change end type (nth(4)) to "After number of occurrences"
    await modal.getByRole("combobox").nth(4).click();
    await page.getByRole("option", { name: /After number of occurrences/i }).click();
    // Set occurrence count
    await modal.locator("input[type='number']").last().fill("2");
  });

  await recorder.step("save recurring task and verify future instances render", async () => {
    await page.getByRole("button", { name: "Create" }).click();
    await expect(page.getByText("Weekly Planning")).toHaveCount(2);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:task_creation_with_recurring_options");
  await recorder.save(testInfo);
});
