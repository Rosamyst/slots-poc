# Testing in production: send a % of production traffic to the staging slot, or clear it.
param(
  [Parameter(Mandatory)][string]$ResourceGroup,
  [Parameter(Mandatory)][string]$AppName,
  [int]$Percent = 10,
  [string]$Slot = "staging",
  [switch]$Clear
)

if ($Clear) {
  az webapp traffic-routing clear -g $ResourceGroup -n $AppName
} else {
  az webapp traffic-routing set -g $ResourceGroup -n $AppName --distribution "$Slot=$Percent"
  az webapp traffic-routing show -g $ResourceGroup -n $AppName
}
