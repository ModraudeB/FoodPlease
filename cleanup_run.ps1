# cleanup_run.ps1 - run this in the repo root (PowerShell)
# Removes logs and Python cache folders safely.

Write-Output 'Running cleanup_run.ps1'

Remove-Item -LiteralPath .\flask_server.err.log -ErrorAction SilentlyContinue
Remove-Item -LiteralPath .\flask_server.out.log -ErrorAction SilentlyContinue
Remove-Item -LiteralPath .\server.log -ErrorAction SilentlyContinue

Remove-Item -Recurse -Force -LiteralPath .\__pycache__ -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force -LiteralPath .\tests\__pycache__ -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force -LiteralPath .\.pytest_cache -ErrorAction SilentlyContinue

Write-Output 'Cleanup finished. Current directory listing:'
Get-ChildItem -Force | Sort-Object Name
