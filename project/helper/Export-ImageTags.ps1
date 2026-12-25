param (
    [Parameter(Mandatory=$true)]
    [string]$SourceAcr
)

# Output file for repository and tag info
$OutputFile = "repository_tags.txt"

# Clear the output file if it exists
if (Test-Path $OutputFile) {
    Clear-Content $OutputFile
}

# Get list of all repositories in the source ACR
$Repositories = az acr repository list --name $SourceAcr --output tsv

# Loop through each repository
foreach ($Repo in $Repositories) {
    # Get list of all tags for the current repository
    $Tags = az acr repository show-tags --name $SourceAcr --repository $Repo --output tsv
    $Tags = $Tags -join ','
    
    # Write repository and tags to the output file
    "$Repo|$Tags" | Add-Content -Path $OutputFile
}

Write-Host "Repository and tag information exported successfully to $OutputFile!" 