# Start app.py with custom environment variable for the process
$project = 'C:\Users\Eduardo\Documents\FoodPlease'
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = 'python'
$psi.Arguments = 'app.py'
$psi.WorkingDirectory = $project
$psi.UseShellExecute = $false
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$psi.EnvironmentVariables['JWT_SECRET_KEY'] = 'change-this-secret'
$proc = [System.Diagnostics.Process]::Start($psi)
Write-Host "Started process id: $($proc.Id)"
Start-Sleep -Seconds 1
# print first lines of stdout if any
if(-not $proc.HasExited){
    if($proc.StandardOutput.Peek() -ge 0){
        $line = $proc.StandardOutput.ReadLine()
        Write-Host "stdout: $line"
    }
}
