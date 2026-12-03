# Azure Deployment Slots PoC (App Service + Function App)

Terraform provisions: 1 Linux plan (S1), 1 web app + `staging` slot, 1 function app + `staging` slot.
Azure DevOps pipeline: build once -> deploy to staging -> smoke test -> approval -> swap -> verify -> auto-rollback.

## 1. Provision (PowerShell)
```powershell
az login
az account set --subscription "<subscription-id>"
cd .\terraform
terraform init
terraform apply -var "subscription_id=$(az account show --query id -o tsv)"
terraform output
```
S1 is billed while it exists. Run `terraform destroy` when finished.

## 2. Manual deployment test (no pipeline needed)
```powershell
$rg   = terraform output -raw resource_group_name
$web  = terraform output -raw web_app_name
$func = terraform output -raw function_app_name
cd ..

# Stamp a version
'{"version":"v1","commit":"local","builtAt":"now"}' | Out-File app\webapp\version.json  -Encoding utf8NoBOM
'{"version":"v1","commit":"local","builtAt":"now"}' | Out-File app\funcapp\version.json -Encoding utf8NoBOM

# Web app -> staging
tar -a -c -f webapp.zip -C app\webapp .
az webapp deploy -g $rg -n $web --slot staging --src-path .\webapp.zip --type zip

# Function app -> staging
# (use tar or PowerShell 7: Windows PowerShell 5.1 Compress-Archive writes backslash paths that Linux can't read)
Push-Location app\funcapp; npm install --omit=dev; Pop-Location
tar -a -c -f func.zip -C app\funcapp .
az functionapp deployment source config-zip -g $rg -n $func --slot staging --src .\func.zip
```
(`-Encoding utf8NoBOM` needs PowerShell 7. On 5.1 use `[IO.File]::WriteAllText(...)`; the apps strip a BOM anyway.)

## 3. Observe, swap, roll back
```powershell
$stg = terraform -chdir=terraform output -raw web_app_staging_url
$prd = terraform -chdir=terraform output -raw web_app_production_url
Invoke-RestMethod $stg    # slot=staging, environment=staging, version=v1
Invoke-RestMethod $prd    # production still empty / old

az webapp deployment slot swap -g $rg -n $web --slot staging --target-slot production
Invoke-RestMethod $prd    # version=v1 BUT environment=production (sticky settings stayed put)
Invoke-RestMethod $stg    # now holds the previous build

# Rollback = swap again
az webapp deployment slot swap -g $rg -n $web --slot staging --target-slot production
```
Function app: same swap with `az functionapp deployment slot swap`. Check `/api/info` on each slot,
and note the `heartbeat` timer only logs in production.

## 4. Extra experiments
- Canary: `.\scripts\canary.ps1 -ResourceGroup $rg -AppName $web -Percent 20`, then call the production URL repeatedly; `-Clear` to reset.
- Swap with preview: `az webapp deployment slot swap ... --action preview`, test, then `--action swap` or `--action reset`.
- Break the app on purpose (return 500 from `/health`) and watch warm-up block the swap.

## 5. Azure DevOps setup
1. Push this repo to Azure Repos/GitHub.
2. Create an ARM service connection named `sc-slots-poc` (Contributor on the resource group).
3. Create Environments `poc-staging` and `poc-production`; add an **Approval** check on `poc-production`.
4. Edit the `variables:` block in `pipelines/azure-pipelines.yml` with the Terraform output names.
5. Create a pipeline from `pipelines/azure-pipelines.yml`.

## Notes
- `sticky_settings` needs a recent azurerm 4.x provider. If your version rejects it, mark the settings
  as slot settings with `az webapp config appsettings set --slot-settings KEY=VALUE` instead.
- Not validated against a live subscription; if `terraform validate` or a task input complains, send me the error.
