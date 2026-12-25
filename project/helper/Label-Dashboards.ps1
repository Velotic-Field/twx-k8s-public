<#
.SYNOPSIS
    Labels Grafana dashboard JSON files by creating Kubernetes configmaps in the "monitoring" namespace.
.DESCRIPTION
    This script processes a given JSON file or directory of JSON files.
    
    For each JSON file:
      1. It resolves the absolute filepath.
      2. It creates a Kubernetes compliant configmap name by:
         - Removing the ".json" extension.
         - Replacing spaces with underscores.
         - Converting to lowercase.
         - Substituting underscores with dashes.
         - Removing any characters other than lowercase letters, digits, or dashes.
         - Trimming leading and trailing dashes.
      3. If a configmap with the generated name exists in the "monitoring" namespace, it will be deleted.
      4. A new configmap is created with the JSON file and is labeled with grafana_dashboard=1.
.PARAMETER InputPath
    The path to a JSON file or a directory containing JSON files.
.EXAMPLE
    .\Label-Dashboards.ps1 "C:\path\to\dashboard.json"
    .\Label-Dashboards.ps1 "C:\path\to\dashboard-directory"
#>

[CmdletBinding()]
param (
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$InputPath
)

# Function: Get-FullPath
# This function returns the absolute path given a relative path.
function Get-FullPath {
    param (
        [Parameter(Mandatory = $true)]
        [string]$Path
    )
    try {
        return (Resolve-Path -Path $Path -ErrorAction Stop).Path
    }
    catch {
        Write-Error "Failed to resolve path: $Path"
        exit 1
    }
}

# Function: Sanitize-Filename
# This function converts a JSON file's name into a Kubernetes compliant configmap name.
function Sanitize-Filename {
    param (
        [Parameter(Mandatory = $true)]
        [string]$FilePath
    )
    # Get the base file name without the extension
    $base = [System.IO.Path]::GetFileNameWithoutExtension($FilePath)

    # Replace spaces with underscores and convert to lowercase
    $base = $base.ToLower() -replace ' ', '_'
    # Replace underscores with dashes (since underscores are not allowed in Kubernetes DNS-1123 labels)
    $base = $base -replace '_', '-'
    # Remove any characters that are not lowercase letters, digits, or dashes
    $base = $base -replace '[^a-z0-9-]', ''
    # Remove any leading or trailing dashes
    $base = $base.Trim('-')
    return $base
}

# Function: Process-JsonFile
# Implements the logic for a single JSON file.
function Process-JsonFile {
    param (
        [Parameter(Mandatory = $true)]
        [string]$JsonFilePath
    )

    if (-not (Test-Path -Path $JsonFilePath -PathType Leaf)) {
        Write-Error "File not found: $JsonFilePath"
        return
    }
    
    # Resolve the full (absolute) path of the JSON file.
    $fullName = Get-FullPath -Path $JsonFilePath

    # Generate a Kubernetes compliant configmap name.
    $configMapName = Sanitize-Filename -FilePath $fullName

    # Check if the configmap already exists in the "monitoring" namespace.
    $configMapExists = $false
    try {
        # Suppress output; if the command fails, an error will be thrown.
        kubectl get configmap $configMapName -n monitoring -ErrorAction Stop | Out-Null
        $configMapExists = $true
    }
    catch {
        $configMapExists = $false
    }

    if ($configMapExists) {
        Write-Output "Deleting existing configmap '$configMapName' in namespace 'monitoring'."
        kubectl delete configmap $configMapName -n monitoring
    }

    Write-Output "Creating configmap '$configMapName' from file '$fullName'."
    kubectl create configmap $configMapName --from-file="$fullName" -n monitoring

    Write-Output "Labeling configmap '$configMapName' with grafana_dashboard=1."
    kubectl label configmap $configMapName grafana_dashboard=1 -n monitoring --overwrite
}

# Main Script Logic

# Validate that the input exists
if (-not (Test-Path -Path $InputPath)) {
    Write-Error "Error: Input '$InputPath' does not exist."
    exit 1
}

# Process the input based on whether it's a file or a directory.
if (Test-Path $InputPath -PathType Leaf) {
    # It's a file. Ensure it has a .json extension.
    if ([System.IO.Path]::GetExtension($InputPath) -ieq ".json") {
        Process-JsonFile -JsonFilePath $InputPath
    }
    else {
        Write-Error "Error: File '$InputPath' is not a .json file."
        exit 1
    }
} 
elseif (Test-Path $InputPath -PathType Container) {
    # It's a directory. Recursively find all .json files.
    $jsonFiles = Get-ChildItem -Path $InputPath -Filter *.json -Recurse -File
    if ($jsonFiles.Count -eq 0) {
        Write-Output "No .json files found in directory '$InputPath'."
        exit 0
    }
    foreach ($file in $jsonFiles) {
        Process-JsonFile -JsonFilePath $file.FullName
    }
} 
else {
    Write-Error "Error: Input '$InputPath' is neither a file nor a directory."
    exit 1
}