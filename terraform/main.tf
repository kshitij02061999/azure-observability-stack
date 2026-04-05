terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.85.0"
    }
  }
}

# --- Log Analytics Workspace ---
resource "azurerm_log_analytics_workspace" "main" {
  name                = "law-${var.project_name}-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = var.environment == "prod" ? 90 : 30

  tags = var.tags
}

# --- Application Insights ---
resource "azurerm_application_insights" "main" {
  name                = "ai-${var.project_name}-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"

  tags = var.tags
}

# --- Azure Monitor Action Group ---
resource "azurerm_monitor_action_group" "critical" {
  name                = "ag-critical-${var.environment}"
  resource_group_name = var.resource_group_name
  short_name          = "critical"

  email_receiver {
    name          = "devops-team"
    email_address = var.alert_email
  }

  webhook_receiver {
    name = "teams-webhook"
    uri  = var.teams_webhook_url
  }

  tags = var.tags
}

# --- Metric Alert: High CPU on AKS ---
resource "azurerm_monitor_metric_alert" "aks_cpu" {
  name                = "alert-aks-high-cpu-${var.environment}"
  resource_group_name = var.resource_group_name
  scopes              = [var.aks_cluster_id]
  description         = "AKS cluster CPU utilization above 85%"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.ContainerService/managedClusters"
    metric_name      = "node_cpu_usage_percentage"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 85
  }

  action {
    action_group_id = azurerm_monitor_action_group.critical.id
  }

  tags = var.tags
}

# --- Metric Alert: High Memory on AKS ---
resource "azurerm_monitor_metric_alert" "aks_memory" {
  name                = "alert-aks-high-memory-${var.environment}"
  resource_group_name = var.resource_group_name
  scopes              = [var.aks_cluster_id]
  description         = "AKS cluster memory utilization above 85%"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.ContainerService/managedClusters"
    metric_name      = "node_memory_working_set_percentage"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 85
  }

  action {
    action_group_id = azurerm_monitor_action_group.critical.id
  }

  tags = var.tags
}

# --- Log Alert: Pod Crash Loop ---
resource "azurerm_monitor_scheduled_query_rules_alert_v2" "pod_crash" {
  name                = "alert-pod-crashloop-${var.environment}"
  resource_group_name = var.resource_group_name
  location            = var.location
  scopes              = [azurerm_log_analytics_workspace.main.id]
  description         = "Pod crash loop detected in AKS"
  severity            = 1

  criteria {
    query = <<-QUERY
      KubePodInventory
      | where ContainerStatusReason == "CrashLoopBackOff"
      | summarize CrashCount = count() by PodName, Namespace, bin(TimeGenerated, 5m)
      | where CrashCount > 3
    QUERY
    time_aggregation_method = "Count"
    operator                = "GreaterThan"
    threshold               = 0
    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  window_duration      = "PT10M"
  evaluation_frequency = "PT5M"

  action {
    action_groups = [azurerm_monitor_action_group.critical.id]
  }

  tags = var.tags
}

# --- Budget Alert for FinOps ---
resource "azurerm_consumption_budget_resource_group" "monthly" {
  name              = "budget-${var.project_name}-${var.environment}"
  resource_group_id = "/subscriptions/${var.subscription_id}/resourceGroups/${var.resource_group_name}"
  amount            = var.monthly_budget
  time_grain        = "Monthly"

  time_period {
    start_date = "2025-01-01T00:00:00Z"
  }

  notification {
    enabled        = true
    threshold      = 80
    operator       = "GreaterThanOrEqualTo"
    contact_emails = [var.alert_email]
  }

  notification {
    enabled        = true
    threshold      = 100
    operator       = "GreaterThanOrEqualTo"
    contact_emails = [var.alert_email]
  }
}

# --- Outputs ---
output "workspace_id" { value = azurerm_log_analytics_workspace.main.id }
output "appinsights_connection_string" {
  value     = azurerm_application_insights.main.connection_string
  sensitive = true
}
