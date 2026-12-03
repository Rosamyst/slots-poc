output "resource_group_name" { value = azurerm_resource_group.rg.name }

output "web_app_name" { value = azurerm_linux_web_app.web.name }
output "web_app_production_url" { value = "https://${azurerm_linux_web_app.web.default_hostname}" }
output "web_app_staging_url" { value = "https://${azurerm_linux_web_app_slot.staging.default_hostname}" }

output "function_app_name" { value = azurerm_linux_function_app.func.name }
output "function_app_production_url" { value = "https://${azurerm_linux_function_app.func.default_hostname}" }
output "function_app_staging_url" { value = "https://${azurerm_linux_function_app_slot.staging.default_hostname}" }
