<#
.SYNOPSIS
    Loads environment variables from a .env file.
.DESCRIPTION
    Reads a .env file and sets each entry as an environment variable.
    Lines starting with '#' or blank lines are ignored.
    This implementation mimics the bash script's logic of:
      export $(grep -v '^#' "$ENV_FILE" | xargs)
.PARAMETER envPath
    Path to the .env file. Defaults to .env in the script's directory.
#>

[CmdletBinding()]
param (
    [Parameter(Position = 0)]
    [string]$envPath = "./.env"
)

if (!(Test-Path $envPath)) {
    Write-Warning "No .env file found at: $envPath"
    exit 1
}

try {
    # Read the file, ignoring lines that start with '#' or are blank
    Get-Content $envPath | Where-Object { $_ -notmatch '^\s*(#|$)' } | ForEach-Object {
        # Split at the first '=' into key and value
        $parts = $_.Split('=', 2)
        if ($parts.Length -eq 2) {
            $key = $parts[0].Trim()
            $value = $parts[1].Trim(' `t"''')  # Trim spaces and quotes similar to bash behavior
            Set-Item -Path "env:$key" -Value $value
        }
    }
    Write-Host "Environment variables loaded from $envPath"
} catch {
    Write-Error "An error occurred while reading the .env file: $_"
}