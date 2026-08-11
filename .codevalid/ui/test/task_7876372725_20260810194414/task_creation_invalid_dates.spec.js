import { test, expect } from "@playwright/test";
import { ExecutionRecorder } from "../../helpers/execution-recorder.js";
import { setupAuthenticatedSession } from "../../helpers/mock-api.js";

function json(route, status, body) {
  return route.fulfill({
    status,
    contentType: "application/json",
    body: JSON.stringify(body),
  });
}

test("User attempts to create a task with start date after due date", async ({ page }, testInfo) => {
  const recorder = new ExecutionRecorder({
    testId: "task_creation_invalid_dates",
    testTitle: testInfo.title,
  });

  await recorder.step("mock empty task list and reject invalid create", async () => {
    await setupAuthenticatedSession(page);
    await page.route("**/api/v1/tasks", async (route) => {
      const method = route.request().method();
      if (method === "GET") return json(route, 200, []);
      if (method === "POST") {
        return json(route, 400, { message: "Start date must be before due date." });
      }
      return route.fallback();
    });
  });

  await recorder.step("open task page and create modal", async () => {
    await page.goto("/task");
    await expect(page.getByRole("heading", { name: "Tasks" })).toBeVisible();
    await page.getByRole("button", { name: "New task" }).click();
    await expect(page.getByRole("heading", { name: "Create task" })).toBeVisible();
  });

  await recorder.step("fill invalid task details", async () => {
    await page.locator('input').nth(0).fill("Invalid Date Task");
    await page.locator('textarea').fill("Should fail validation.");
    await page.getByRole("button", { name: /Select start date|Pick a date/i }).nth(0).click();
    await page.getByRole("gridcell", { name: "15" }).first().click();
    await page.getByRole("button", { name: /Select due date|Pick a date/i }).nth(1).click();
    await page.getByRole("gridcell", { name: "10" }).first().click();
    await page.getByRole("button", { name: /Select priority/i }).click();
    await page.getByRole("option", { name: "P2 (Medium)" }).click();
    await page.getByRole("button", { name: /Select status/i }).click();
    await page.getByRole("option", { name: /Pending/i }).click();
    await page.getByRole("button", { name: /Select effort/i }).click();
    await page.getByRole("option").filter({ hasText: /Low/i }).click();
    await page.locator('input').nth(1).fill("Keep hidden on failure.");
  });

  await recorder.step("attempt save and verify validation", async () => {
    await page.getByRole("button", { name: "Create" }).click();
    await expect(page.getByRole("alert")).toContainText("Start date must be before due date.");
    await expect(page.getByText("Invalid Date Task")).toHaveCount(0);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:task_creation_invalid_dates");
  await recorder.save(testInfo);
});
