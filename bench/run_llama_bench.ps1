# Raw speed with the kit's own llama-bench (Vulkan build). Localhost only, nothing is written to disk by this script.
# Usage (from anywhere):  .\run_llama_bench.ps1 -KitRoot 'USB_DRIVE:\llm-kit' -ModelRel 'models\MedGemma-2-E4B-it\medgemma-2-E4B-it-Q4_K_M.gguf' -Label medgemma2-e4b
param([string]$KitRoot = 'USB_DRIVE:\llm-kit', [Parameter(Mandatory)][string]$ModelRel, [Parameter(Mandatory)][string]$Label,
      [string]$Backend = 'windows-vulkan', [int]$Prompt = 512, [int]$Gen = 128, [int]$Reps = 3)
$exe = Join-Path $KitRoot "llama.cpp\$Backend\llama-bench.exe"
$model = Join-Path $KitRoot $ModelRel
$psi = New-Object Diagnostics.ProcessStartInfo
$psi.FileName = $exe
$psi.Arguments = "-m `"$model`" -p $Prompt -n $Gen -r $Reps -ngl 99 -o json"
$psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
$sw = [Diagnostics.Stopwatch]::StartNew()
$p = [Diagnostics.Process]::Start($psi)
$outT = $p.StandardOutput.ReadToEndAsync(); $errT = $p.StandardError.ReadToEndAsync()
$ms = Start-MemSampler -ProcId $p.Id
$p.WaitForExit()
$mem = Stop-MemSampler $ms
$sw.Stop()
$json = $outT.Result
$parsed = $null; try { $parsed = $json | ConvertFrom-Json } catch { }
$rec = [ordered]@{ kind = 'llama-bench'; label = $Label; model_file = (Split-Path $model -Leaf); model_size_gib = [math]::Round((Get-Item $model).Length / 1GB, 2);
    exit_code = $p.ExitCode; wall_seconds = [math]::Round($sw.Elapsed.TotalSeconds, 1); memory = $mem; bench = $parsed; stderr_tail = (($errT.Result -split "`n") | Select-Object -Last 3) -join ' | ' }
'##RESULT##' + ($rec | ConvertTo-Json -Depth 8 -Compress) + '##END##'
