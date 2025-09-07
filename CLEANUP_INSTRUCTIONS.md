Cleanup instructions (PowerShell) - run these in the repo root to remove logs and caches.

# Safe cleanup commands for Windows PowerShell

# Delete log files
Remove-Item -LiteralPath .\flask_server.err.log -ErrorAction SilentlyContinue
Remove-Item -LiteralPath .\flask_server.out.log -ErrorAction SilentlyContinue
Remove-Item -LiteralPath .\server.log -ErrorAction SilentlyContinue

# Remove Python caches
Remove-Item -Recurse -Force -LiteralPath .\__pycache__ -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force -LiteralPath .\tests\__pycache__ -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force -LiteralPath .\.pytest_cache -ErrorAction SilentlyContinue

# Verify
Get-ChildItem -Force | Sort-Object Name

# Notes
# - These commands use -ErrorAction SilentlyContinue to avoid stopping on missing files.
# - Run PowerShell as the same user who owns the files if encountering permission errors.
