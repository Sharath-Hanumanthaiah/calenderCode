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
  });

  await recorder.step("fill recurring task details", async () => {
    await page.locator('input').nth(0).fill("Weekly Planning");
    await page.locator('textarea').fill("Recurring weekly planning task.");
    await page.getByRole("button", { name: /Select start date|Pick a date/i }).nth(0).click();
    await page.getByRole("gridcell", { name: "10" }).first().click();
    await page.getByRole("button", { name: /Select due date|Pick a date/i }).nth(1).click();
    await page.getByRole("gridcell", { name: "10" }).first().click();
    await page.getByRole("button", { name: /Select priority/i }).click();
    await page.getByRole("option", { name: "P2 (Medium)" }).click();
    await page.getByRole("button", { name: /Select status/i }).click();
    await page.getByRole("option", { name: /Pending/i }).click();
    await page.getByRole("button", { name: /Select effort/i }).click();
    await page.getByRole("option").filter({ hasText: /Medium/i }).click();
    await page.locator('input').nth(1).fill("Repeat weekly.");
    await page.getByLabel(/Recurring task/i).check();
    await page.getByRole("button").filter({ hasText: /^Daily$|^Weekly$|^Monthly$/ }).first().click();
    await page.getByRole("option", { name: "Weekly" }).click();
    await page.locator('input[type="number"]').nth(0).fill("1");
    await page.getByRole("button").filter({ hasText: /On date|After number of occurrences/i }).click();
    await page.getByRole("option", { name: /After number of occurrences/i }).click();
    await page.locator('input[type="number"]').nth(1).fill("2");
  });

  await recorder.step("save recurring task and verify future instances render", async () => {
    await page.getByRole("button", { name: "Create" }).click();
    await expect(page.getByText("Weekly Planning")).toHaveCount(2);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:task_creation_with_recurring_options");
  await recorder.save(testInfo);
});
