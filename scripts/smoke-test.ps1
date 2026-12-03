param(
  [Parameter(Mandatory)][string]$Url,
  [Parameter(Mandatory)][string]$ExpectedVersion,
  [int]$Retries = 12,
  [int]$DelaySeconds = 10
)

for ($i = 1; $i -le $Retries; $i++) {
  try {
    $r = Invoke-RestMethod -Uri $Url -TimeoutSec 20
    if ($r.version -eq $ExpectedVersion) {
      Write-Host "OK: $Url -> version $($r.version), slot $($r.slot), env $($r.environment)"
      exit 0
    }
    Write-Host "Attempt $i/${Retries}: got version '$($r.version)', expected '$ExpectedVersion'"
  }
  catch {
    Write-Host "Attempt $i/${Retries} failed: $($_.Exception.Message)"
  }
  Start-Sleep -Seconds $DelaySeconds
}

Write-Error "Smoke test failed for $Url"
exit 1
