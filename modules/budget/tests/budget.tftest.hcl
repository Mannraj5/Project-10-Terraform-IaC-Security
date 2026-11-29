mock_provider "aws" {}

variables {
  name         = "p10-test-budget"
  limit_usd    = 2
  alert_emails = ["alerts@example.com"]
  owner        = "manraj"
}

run "alerts_on_actual_and_forecast" {
  command = plan

  assert {
    condition     = length(aws_budgets_budget.this.notification) == 2
    error_message = "Expected two alerts: actual spend at 80% and forecast at 100%."
  }

  assert {
    condition     = toset([for n in aws_budgets_budget.this.notification : n.notification_type]) == toset(["ACTUAL", "FORECASTED"])
    error_message = "One alert must be on actual spend and one on the forecast."
  }

  assert {
    condition     = aws_budgets_budget.this.limit_amount == "2.00" && aws_budgets_budget.this.time_unit == "MONTHLY"
    error_message = "The limit must be US$2.00 a month."
  }
}

run "rejects_budget_over_20" {
  command = plan

  variables {
    limit_usd = 50
  }

  expect_failures = [var.limit_usd]
}

run "rejects_no_recipients" {
  command = plan

  variables {
    alert_emails = []
  }

  expect_failures = [var.alert_emails]
}
