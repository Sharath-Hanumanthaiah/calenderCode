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
    const modal = page.locator(".fixed.inset-0.z-50").last();
    await modal.locator("input").first().fill("Invalid Date Task");
    await modal.locator("textarea").fill("Should fail validation.");
    // Pick start date (day 20), then due date (day 10) so start > due
    await modal.getByRole("button", { name: "Select start date" }).click();
    await page.getByRole("gridcell", { name: "20" }).first().click();
    await modal.getByRole("button", { name: "Select due date" }).click();
    await page.getByRole("gridcell", { name: "10" }).first().click();
    // Select priority (nth(0) among comboboxes in modal)
    await modal.getByRole("combobox").nth(0).click();
    await page.getByRole("option", { name: "P2 (Medium)" }).click();
    // Select status (nth(1))
    await modal.getByRole("combobox").nth(1).click();
    await page.getByRole("option", { name: /Pending/i }).click();
    // Select effort (nth(2))
    await modal.getByRole("combobox").nth(2).click();
    await page.getByRole("option").filter({ hasText: /Low/i }).click();
    await modal.locator("input").nth(1).fill("Keep hidden on failure.");
  });

  await recorder.step("attempt save and verify validation", async () => {
    await page.getByRole("button", { name: "Create" }).click();
    // Client-side validation fires first with this message (before API call)
    await expect(page.getByRole("alert")).toContainText("Due date must be on or after the start date.");
    await expect(page.getByText("Invalid Date Task")).toHaveCount(0);
  });

  console.log("CODEVALID_TEST_ASSERTION_OK:task_creation_invalid_dates");
  await recorder.save(testInfo);
});
