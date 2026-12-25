$PROJECT_DIR = "project"  # Define project directory path

# Check if .env exists
if (-Not (Test-Path ".env")) {
    Write-Error "Error: .env file not found in current directory"
    exit 1
}

# Check if project directory exists
if (-Not (Test-Path $PROJECT_DIR)) {
    Write-Error "Error: $PROJECT_DIR directory not found in current directory"
    exit 1
}

# Remove existing env.template if it exists
$templatePath = Join-Path $PROJECT_DIR "env.template"
if (Test-Path $templatePath) {
    Remove-Item $templatePath
}

# Process .env file
Get-Content ".env" | ForEach-Object {
    $line = $_
    
    # Copy empty lines or comments as is
    if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith("#")) {
        Add-Content -Path $templatePath -Value $line
        return
    }
    
    # Split line into variable name and value
    $varName = $line.Split("=")[0]
    
    # Handle special cases
    if ($varName -in "SUBSCRIPTION_NAME", "TENANT_ID", "DB_ADMIN_PASSWORD") {
        Add-Content -Path $templatePath -Value $line
    }
    else {
        Add-Content -Path $templatePath -Value "$varName="
    }
}

Write-Host "env.template created successfully in $PROJECT_DIR directory" 