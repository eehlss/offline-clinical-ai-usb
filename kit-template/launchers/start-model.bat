@echo off
REM Generic launcher for a portable llama.cpp kit.  RESEARCH AND TEACHING ONLY. NO PATIENT DATA.
REM Usage:  start-model.bat <model.gguf relative to the kit root> [mmproj.gguf relative to the kit root] [port]
REM Layout expected under the kit root (the folder above launchers\):
REM     llama.cpp\windows-vulkan\llama-server.exe   (AMD / Intel GPUs)   llama.cpp\windows-cuda\...   (NVIDIA only)   llama.cpp\windows-cpu\...
REM Backend choice: set BACKEND=cuda only on a machine with an NVIDIA GPU. The default is vulkan, then cpu.
REM (In our own kit the shipped launchers tried the CUDA folder first; on an AMD machine that silently ran on the CPU. See the README.)
REM Binds 127.0.0.1 only - do not expose it on a network.
setlocal
set "ROOT=%~dp0.."
set "MODEL=%ROOT%\%~1"
set "MMPROJ=%~2"
set "PORT=%~3"
if "%PORT%"=="" set "PORT=8080"
if "%BACKEND%"=="" set "BACKEND=vulkan"
set "BIN=%ROOT%\llama.cpp\windows-%BACKEND%\llama-server.exe"
if not exist "%BIN%" set "BIN=%ROOT%\llama.cpp\windows-vulkan\llama-server.exe"
if not exist "%BIN%" set "BIN=%ROOT%\llama.cpp\windows-cpu\llama-server.exe"
if not exist "%BIN%" ( echo No llama-server.exe found under llama.cpp\ & exit /b 1 )
if not exist "%MODEL%" ( echo Model not found: %MODEL% & exit /b 1 )
echo Using %BIN%
if defined MMPROJ (
  "%BIN%" -m "%MODEL%" --mmproj "%ROOT%\%MMPROJ%" --no-mmproj-offload --host 127.0.0.1 --port %PORT% -c 16384 -ngl 99 --jinja --temp 1.0 --top-p 0.95 --top-k 64
) else (
  "%BIN%" -m "%MODEL%" --host 127.0.0.1 --port %PORT% -c 16384 -ngl 99 --jinja --temp 1.0 --top-p 0.95 --top-k 64
)
