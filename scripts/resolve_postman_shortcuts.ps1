$folder = 'C:\Users\Eduardo\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Postman'
if (Test-Path $folder) {
    Get-ChildItem -Path $folder -Filter *.lnk -Recurse | ForEach-Object {
        $s = (New-Object -ComObject WScript.Shell).CreateShortcut($_.FullName)
        Write-Output "Link: $($_.FullName)"
        Write-Output "Target: $($s.TargetPath)"
        Write-Output "Args: $($s.Arguments)"
        Write-Output '---'
    }
} else {
    Write-Output "Folder not found: $folder"
}
