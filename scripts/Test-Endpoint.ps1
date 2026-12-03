<#
.SYNOPSIS
  Test an OpenAI-compatible endpoint before adding it to GitHub Copilot (Custom Endpoint).
.DESCRIPTION
  1. Lists the models the endpoint offers (GET <BaseUrl>/models), if it has that route.
  2. Sends one short chat request (POST <BaseUrl>/chat/completions) with your options.
  The API key is read from an environment variable, never from the command line, and is never printed.
.PREREQUISITES
  Windows PowerShell 5.1 or PowerShell 7. The key in an environment variable.
.EXAMPLE
  $env:DEEPSEEK_API_KEY = "<your key>"
  .\Test-Endpoint.ps1 -BaseUrl https://api.deepseek.com -Model deepseek-flash -KeyEnv DEEPSEEK_API_KEY -Effort high
.EXAMPLE
  .\Test-Endpoint.ps1 -BaseUrl https://api.commandcode.ai/provider/v1 -Model moonshotai/Kimi-K3.1-Pro -KeyEnv CC_API_KEY -Effort high -TopP 0.95
#>
param(
  [Parameter(Mandatory)] [string] $BaseUrl,
  [Parameter(Mandatory)] [string] $Model,
  [Parameter(Mandatory)] [string] $KeyEnv,
  [string] $Effort = '',
  [double] $TopP = -1,
  [double] $Temperature = -1,
  [switch] $SkipList
)
$ErrorActionPreference = 'Stop'
$key = [Environment]::GetEnvironmentVariable($KeyEnv)
if (-not $key) { $key = [Environment]::GetEnvironmentVariable($KeyEnv, 'User') }
if (-not $key) { Write-Host "Environment variable '$KeyEnv' is empty. Set it first." -ForegroundColor Red; exit 1 }
$base = $BaseUrl.TrimEnd('/')
$headers = @{ Authorization = "Bearer $key"; 'Content-Type' = 'application/json' }

if (-not $SkipList) {
  Write-Host "== GET $base/models" -ForegroundColor Cyan
  try {
    $list = Invoke-RestMethod -Uri "$base/models" -Headers $headers -Method Get -TimeoutSec 60
    $items = @($list.data)
    Write-Host ("{0} models" -f $items.Count)
    $hit = $items | Where-Object { $_.id -eq $Model }
    if ($hit) { Write-Host "Model '$Model' found:" -ForegroundColor Green; $hit | ConvertTo-Json -Depth 6 | Write-Host }
    else { Write-Host "Model '$Model' not in the list (some providers hide models; the chat test below decides)." -ForegroundColor Yellow }
  } catch { Write-Host "No model list: $($_.Exception.Message)" -ForegroundColor Yellow }
}

$body = @{ model = $Model; max_tokens = 400; stream = $false; messages = @(@{ role = 'user'; content = 'Say OK' }) }
if ($Effort) { $body.reasoning_effort = $Effort }
if ($TopP -ge 0) { $body.top_p = $TopP }
if ($Temperature -ge 0) { $body.temperature = $Temperature }
Write-Host "== POST $base/chat/completions  (model=$Model effort=$Effort)" -ForegroundColor Cyan
$sw = [Diagnostics.Stopwatch]::StartNew()
try {
  $r = Invoke-RestMethod -Uri "$base/chat/completions" -Headers $headers -Method Post -Body ($body | ConvertTo-Json -Depth 6) -TimeoutSec 180
  $sw.Stop()
  Write-Host ("Answer: {0}" -f $r.choices[0].message.content) -ForegroundColor Green
  if ($r.choices[0].message.reasoning_content) { Write-Host "Thinking output: yes" }
  if ($r.usage) { Write-Host ("Tokens: in {0} | out {1}" -f $r.usage.prompt_tokens, $r.usage.completion_tokens) }
  Write-Host ("Time: {0:N1} s - use the same id + url + options in Copilot." -f $sw.Elapsed.TotalSeconds)
} catch {
  $msg = $_.ErrorDetails.Message; if (-not $msg) { $msg = $_.Exception.Message }
  Write-Host "Request failed: $msg" -ForegroundColor Red
  Write-Host "See the Troubleshooting table in README.md." -ForegroundColor Yellow
  exit 2
}
