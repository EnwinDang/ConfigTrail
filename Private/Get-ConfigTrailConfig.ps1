function Get-ConfigTrailConfig {
    <#
    .SYNOPSIS
        Leest config.psd1 in en controleert of alle verplichte instellingen aanwezig zijn.
    .PARAMETER Path
        Pad naar het configuratiebestand. Standaard: config.psd1 in de modulemap.
    .EXAMPLE
        $config = Get-ConfigTrailConfig -Verbose
    .EXAMPLE
        $config = Get-ConfigTrailConfig -Path 'C:\ConfigTrail\config.psd1'
    .OUTPUTS
        PSCustomObject met de instellingen.
    #>
    [CmdletBinding()]
    param(
        [Parameter()]
        [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
        [string]$Path = (Join-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -ChildPath 'config.psd1')
    )

    # Deel 2: het bestand inlezen als data (er wordt geen code uitgevoerd).
    Write-Verbose "Configuratie inlezen uit: $Path"
    try {
        $data = Import-PowerShellDataFile -Path $Path -ErrorAction Stop
    }
    catch {
        throw "Kon het configuratiebestand '$Path' niet inlezen: $_"
    }

    # Deel 3: controleren of elke verplichte instelling aanwezig is.
    $requiredKeys = @(
        'SnapshotPath',
        'LogPath',
        'SnapshotIntervalMinutes',
        'Components',
        'DomainController',
        'DnsServer',
        'DnsZones',
        'SensitiveGroups'
    )

    foreach ($key in $requiredKeys) {
        if (-not $data.ContainsKey($key)) {
            throw "Verplichte instelling '$key' ontbreekt in '$Path'."
        }
        Write-Verbose "Instelling gevonden: $key"
    }

    # Deel 4: de hashtable omzetten naar een PSCustomObject en teruggeven.
    Write-Verbose 'Configuratie is geldig.'
    $config = [PSCustomObject]$data
    return $config
}
