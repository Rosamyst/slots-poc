resource "random_string" "suffix" {
  length  = 5
  special = false
  upper   = false
}

locals {
  suffix = random_string.suffix.result
  tags = {
    project = "deployment-slots-poc"
    managed = "terraform"
  }

  # Swap warm-up: App Service pings this path on the *source* slot and waits for
  # the expected status before it flips the virtual IPs.
  web_warmup = {
    WEBSITE_SWAP_WARMUP_PING_PATH     = "/health"
    WEBSITE_SWAP_WARMUP_PING_STATUSES = "200"
  }
  func_warmup = {
    WEBSITE_SWAP_WARMUP_PING_PATH     = "/api/health"
    WEBSITE_SWAP_WARMUP_PING_STATUSES = "200"
  }
}

resource "azurerm_resource_group" "rg" {
  name     = "rg-${var.prefix}-${local.suffix}"
  location = var.location
  tags     = local.tags
}

# One shared plan: the web app, the function app AND all their slots run on these workers.
resource "azurerm_service_plan" "plan" {
  name                = "asp-${var.prefix}-${local.suffix}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  os_type             = "Linux"
  sku_name            = var.sku_name
  tags                = local.tags
}

resource "azurerm_storage_account" "func" {
  name                     = "st${var.prefix}${local.suffix}"
  resource_group_name      = azurerm_resource_group.rg.name
  location                 = azurerm_resource_group.rg.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

# ======================= WEB APP =======================
resource "azurerm_linux_web_app" "web" {
  name                = "app-${var.prefix}-web-${local.suffix}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  service_plan_id     = azurerm_service_plan.plan.id
  https_only          = true
  tags                = local.tags

  site_config {
    always_on                         = true
    health_check_path                 = "/health"
    health_check_eviction_time_in_min = 5

    application_stack {
      node_version = "20-lts"
    }
  }

  app_settings = merge(local.web_warmup, {
    APP_ENV        = "production"
    FEATURE_BANNER = "PROD"
  })

  # Slot (sticky) settings: these stay with the SLOT during a swap instead of moving with the code.
  sticky_settings {
    app_setting_names = ["APP_ENV", "FEATURE_BANNER"]
  }

  lifecycle {
    ignore_changes = [app_settings["WEBSITE_RUN_FROM_PACKAGE"]]
  }
}

resource "azurerm_linux_web_app_slot" "staging" {
  name           = "staging"
  app_service_id = azurerm_linux_web_app.web.id
  https_only     = true
  tags           = local.tags

  site_config {
    always_on                         = true
    health_check_path                 = "/health"
    health_check_eviction_time_in_min = 5

    application_stack {
      node_version = "20-lts"
    }
  }

  app_settings = merge(local.web_warmup, {
    APP_ENV        = "staging"
    FEATURE_BANNER = "STAGING"
  })

  lifecycle {
    ignore_changes = [app_settings["WEBSITE_RUN_FROM_PACKAGE"]]
  }
}

# ======================= FUNCTION APP =======================
resource "azurerm_linux_function_app" "func" {
  name                       = "func-${var.prefix}-${local.suffix}"
  resource_group_name        = azurerm_resource_group.rg.name
  location                   = azurerm_resource_group.rg.location
  service_plan_id            = azurerm_service_plan.plan.id
  storage_account_name       = azurerm_storage_account.func.name
  storage_account_access_key = azurerm_storage_account.func.primary_access_key
  https_only                 = true
  tags                       = local.tags

  site_config {
    always_on                         = true
    health_check_path                 = "/api/health"
    health_check_eviction_time_in_min = 5

    application_stack {
      node_version = "20"
    }
  }

  app_settings = merge(local.func_warmup, {
    APP_ENV = "production"
    # Timer trigger enabled in production...
    "AzureWebJobs.heartbeat.Disabled" = "false"
  })

  sticky_settings {
    app_setting_names = ["APP_ENV", "AzureWebJobs.heartbeat.Disabled"]
  }

  lifecycle {
    ignore_changes = [app_settings["WEBSITE_RUN_FROM_PACKAGE"]]
  }
}

resource "azurerm_linux_function_app_slot" "staging" {
  name                       = "staging"
  function_app_id            = azurerm_linux_function_app.func.id
  storage_account_name       = azurerm_storage_account.func.name
  storage_account_access_key = azurerm_storage_account.func.primary_access_key
  https_only                 = true
  tags                       = local.tags

  site_config {
    always_on                         = true
    health_check_path                 = "/api/health"
    health_check_eviction_time_in_min = 5

    application_stack {
      node_version = "20"
    }
  }

  app_settings = merge(local.func_warmup, {
    APP_ENV = "staging"
    # ...but DISABLED in staging so two slots don't both run the timer / drain the same queues.
    "AzureWebJobs.heartbeat.Disabled" = "true"
  })

  lifecycle {
    ignore_changes = [app_settings["WEBSITE_RUN_FROM_PACKAGE"]]
  }
}
