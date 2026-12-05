# Verify model files against a checksums.sha256 file (lines: "<sha256>  models/<folder>/<file>"). Read-only.
param([string]$KitRoot = 'USB_DRIVE:\llm-kit')
Get-Content (Join-Path $KitRoot 'checksums.sha256') | ForEach-Object {
    $h, $rel = ($_ -split '\s+', 2)
    $p = Join-Path $KitRoot ($rel.Trim() -replace '/', '\')
    if (-not (Test-Path $p)) { "MISSING  $rel"; return }
    $a = (Get-FileHash $p -Algorithm SHA256).Hash.ToLower()
    if ($a -eq $h.ToLower()) { "OK       $rel" } else { "BAD      $rel" }
}
