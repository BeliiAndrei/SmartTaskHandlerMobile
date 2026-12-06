<#
.SYNOPSIS
    Creates the Azure resources for the PAM backend and deploys it.

.DESCRIPTION
    Run once to provision everything, then re-run any time to redeploy the
    current contents of server/. Requires the Azure CLI (`az`) and the .NET SDK.

    What it creates:
      * a resource group
      * a Linux App Service plan (F1 = free tier by default)
      * a Web App on .NET 10, HTTPS-only, with the app settings the backend
        needs (JWT_SECRET, DATA_DIR, ADMIN_EMAILS)
    and then publishes server/ and uploads it as a ZIP.

.EXAMPLE
    ./deploy/azure-setup.ps1 -AppName pam-sth-belii -AdminEmail me@example.com

.EXAMPLE
    # In Azure Cloud Shell: create the resources only, then deploy via GitHub Actions
    ./deploy/azure-setup.ps1 -AppName pam-sth-belii -ProvisionOnly

.NOTES
    -AppName must be globally unique: it becomes https://<AppName>.azurewebsites.net
#>
[CmdletBinding()]
param(
    # Globally unique name -> https://<AppName>.azurewebsites.net
    [Parameter(Mandatory = $true)][string]$AppName,

    # The account promoted to the 'administrator' role (register it in the app
    # first; the role is applied on the next backend start).
    [string]$AdminEmail = '',

    [string]$ResourceGroup = 'pam-smarttask-rg',
    [string]$Location      = 'westeurope',
    [string]$PlanName      = 'pam-smarttask-plan',

    # F1 is the free tier (60 CPU-min/day, app sleeps when idle).
    # B1 is a paid tier (~10-15 EUR/month): no quota, no sleeping.
    [ValidateSet('F1', 'B1')][string]$Sku = 'F1',

    # Skip provisioning and only push new code.
    [switch]$DeployOnly,

    # Only create the Azure resources; build and upload nothing. This is the
    # mode for Azure Cloud Shell, which has `az` but no guaranteed .NET 10 SDK:
    # provision here, then let the GitHub Actions workflow build and deploy.
    [switch]$ProvisionOnly
)

$ErrorActionPreference = 'Stop'
$repoRoot   = Split-Path -Parent $PSScriptRoot
$serverProj = Join-Path $repoRoot 'server/PamBackend.csproj'
$publishDir = Join-Path $repoRoot 'server/bin/azure-publish'
$zipPath    = Join-Path $repoRoot 'server/bin/azure-publish.zip'

function Require-Command([string]$name, [string]$hint) {
    if (-not (Get-Command $name -ErrorAction SilentlyContinue)) {
        throw "'$name' not found. $hint"
    }
}

if ($DeployOnly -and $ProvisionOnly) {
    throw '-DeployOnly and -ProvisionOnly are mutually exclusive.'
}

Require-Command az 'Install the Azure CLI: https://aka.ms/installazurecliwindows'
# -ProvisionOnly never builds, so it does not need the .NET SDK (that is the
# point of it: Cloud Shell has `az` but not necessarily .NET 10).
if (-not $ProvisionOnly) {
    Require-Command dotnet 'Install the .NET SDK: https://dotnet.microsoft.com/download'
}

Write-Host '==> Azure account' -ForegroundColor Cyan
$account = az account show 2>$null
if (-not $account) {
    Write-Host 'Not signed in; opening the browser...' -ForegroundColor Yellow
    az login | Out-Null
    $account = az account show
}
$subscription = ($account | ConvertFrom-Json).name
Write-Host "    subscription: $subscription"

if (-not $DeployOnly) {
    Write-Host '==> Resource group' -ForegroundColor Cyan
    az group create --name $ResourceGroup --location $Location --output none
    if ($LASTEXITCODE -ne 0) { throw 'az group create failed' }

    Write-Host "==> App Service plan ($Sku, Linux)" -ForegroundColor Cyan
    az appservice plan create `
        --name $PlanName --resource-group $ResourceGroup `
        --location $Location --sku $Sku --is-linux --output none
    if ($LASTEXITCODE -ne 0) { throw 'az appservice plan create failed' }

    Write-Host '==> Web App (.NET 10)' -ForegroundColor Cyan
    az webapp create `
        --name $AppName --resource-group $ResourceGroup `
        --plan $PlanName --runtime 'DOTNETCORE:10.0' --output none
    if ($LASTEXITCODE -ne 0) {
        throw "az webapp create failed. The name '$AppName' may already be taken - try another."
    }

    Write-Host '==> App settings' -ForegroundColor Cyan
    # A fresh random signing key: every token issued by the dev default
    # ('dev-secret-change-me') would otherwise be accepted by the cloud too.
    $jwtSecret = [Convert]::ToBase64String([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
    $settings = @(
        "JWT_SECRET=$jwtSecret",
        'DATA_DIR=/home/data', # only /home survives restarts and redeploys
        'PORT=8080'
    )
    if ($AdminEmail) { $settings += "ADMIN_EMAILS=$AdminEmail" }
    az webapp config appsettings set `
        --name $AppName --resource-group $ResourceGroup `
        --settings $settings --output none
    if ($LASTEXITCODE -ne 0) { throw 'az webapp config appsettings set failed' }

    Write-Host '==> HTTPS only' -ForegroundColor Cyan
    az webapp update --name $AppName --resource-group $ResourceGroup `
        --https-only true --output none

    # New Web Apps may be created with SCM basic authentication disabled, and
    # then "Download publish profile" is greyed out in the portal and the
    # GitHub Actions deploy fails on authentication. Enabling it is what makes
    # the publish-profile workflow usable. A failure here is not fatal: the
    # local `-DeployOnly` path signs in with the CLI instead.
    Write-Host '==> SCM basic auth (for the publish profile)' -ForegroundColor Cyan
    az resource update `
        --resource-group $ResourceGroup --namespace Microsoft.Web `
        --resource-type basicPublishingCredentialsPolicies --name scm `
        --parent "sites/$AppName" --set properties.allow=true --output none 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Host '    could not change it; if the publish profile is unavailable,' -ForegroundColor Yellow
        Write-Host '    enable it in the portal: Web App -> Configuration -> SCM Basic Auth Publishing Credentials' -ForegroundColor Yellow
        $global:LASTEXITCODE = 0
    }
}

if ($ProvisionOnly) {
    $baseUrl = "https://$AppName.azurewebsites.net"
    Write-Host ''
    Write-Host "Resources are ready: $baseUrl" -ForegroundColor Green
    Write-Host '(nothing is deployed yet - the app answers 404 until the first deploy)'
    Write-Host ''
    Write-Host 'Next: let GitHub Actions build and deploy the backend.' -ForegroundColor Cyan
    Write-Host "  1. Portal -> Web App '$AppName' -> Overview -> Download publish profile"
    Write-Host '  2. GitHub -> Settings -> Secrets and variables -> Actions -> New repository secret'
    Write-Host '     name: AZURE_WEBAPP_PUBLISH_PROFILE, value: the whole downloaded file'
    Write-Host "  3. Check AZURE_WEBAPP_NAME in .github/workflows/azure-backend.yml is '$AppName'"
    Write-Host '  4. Push to main, or run the workflow by hand from the Actions tab'
    return
}

Write-Host '==> dotnet publish' -ForegroundColor Cyan
if (Test-Path $publishDir) { Remove-Item $publishDir -Recurse -Force }
dotnet publish $serverProj -c Release -o $publishDir --nologo
if ($LASTEXITCODE -ne 0) { throw 'dotnet publish failed' }

Write-Host '==> zip' -ForegroundColor Cyan
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
Compress-Archive -Path (Join-Path $publishDir '*') -DestinationPath $zipPath

Write-Host '==> deploy' -ForegroundColor Cyan
az webapp deploy --name $AppName --resource-group $ResourceGroup `
    --src-path $zipPath --type zip --output none
if ($LASTEXITCODE -ne 0) { throw 'az webapp deploy failed' }

$baseUrl = "https://$AppName.azurewebsites.net"
Write-Host '==> waiting for /health' -ForegroundColor Cyan
$ok = $false
foreach ($attempt in 1..10) {
    Start-Sleep -Seconds 10
    try {
        $response = Invoke-RestMethod -Uri "$baseUrl/health" -TimeoutSec 20
        if ($response.status -eq 'ok') { $ok = $true; break }
    } catch {
        Write-Host "    attempt $attempt - not ready yet" -ForegroundColor DarkGray
    }
}

Write-Host ''
if ($ok) {
    Write-Host "Backend is live: $baseUrl" -ForegroundColor Green
    Write-Host ''
    Write-Host 'Point the app at it with:' -ForegroundColor Cyan
    Write-Host "  flutter run --dart-define=API_BASE_URL=$baseUrl"
    Write-Host "  flutter build apk --release --dart-define=API_BASE_URL=$baseUrl"
} else {
    Write-Host "Deployed, but $baseUrl/health did not answer yet." -ForegroundColor Yellow
    Write-Host 'Check the log stream:' -ForegroundColor Yellow
    Write-Host "  az webapp log tail --name $AppName --resource-group $ResourceGroup"
}
