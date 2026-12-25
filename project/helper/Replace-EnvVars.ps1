<#
.SYNOPSIS
    Replaces environment variables in a template file.
.DESCRIPTION
    This script reads a template file and replaces all environment variable references
    with their actual values.
.PARAMETER TemplateFile
    Path to the template file containing environment variable references.
.PARAMETER OutputFile
    Optional path to write the processed content. If not specified, outputs to console.
.EXAMPLE
    .\Replace-EnvVars.ps1 -TemplateFile "template.txt" -OutputFile "output.txt"
.EXAMPLE
    # File input
    .\Replace-EnvVars.ps1 template.yaml -OutputFile output.yaml
.EXAMPLE
    # Stdin input
    Get-Content template.yaml | .\Replace-EnvVars.ps1 -OutputFile output.yaml
#>
param(
    [Parameter(Mandatory=$false, Position=0, HelpMessage="Path to the template file")]
    [ValidateScript({
        if ($_) {
            if (-not (Test-Path $_)) {
                throw "Template file not found"
            }
        }
        return $true
    })]
    [string]$TemplateFile,
    
    [Parameter(Mandatory=$false, HelpMessage="Path to the output file")]
    [ValidateScript({
        if ($_) {
            $directory = Split-Path $_ -Parent
            if (-not (Test-Path $directory)) {
                throw "Output directory does not exist"
            }
        }
        return $true
    })]
    [string]$OutputFile,

    [switch]$WhatIf
)

try {
    # Get content from file or stdin
    if ($TemplateFile) {
        Write-Verbose "Reading template file: $TemplateFile"
        $content = Get-Content $TemplateFile -Raw -Encoding UTF8
    } else {
        Write-Verbose "Reading content from stdin"
        $content = $input | Out-String
    }

    # Process the content
    $processedContent = [Environment]::ExpandEnvironmentVariables($content)

    # If OutputFile is specified, write to file; otherwise write to console
    if ($OutputFile) {
        if ($WhatIf) {
            Write-Host "WhatIf: Would write processed content to: $OutputFile"
        }
        else {
            [System.IO.File]::WriteAllText($OutputFile, $processedContent, [System.Text.Encoding]::UTF8)
            Write-Host "Processed content written to: $OutputFile"
        }
    } else {
        Write-Output $processedContent
    }
} catch {
    Write-Error "Error processing template: $_"
    exit 1
}
