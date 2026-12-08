Function Save-ConfigTrailJson {
    <#
    .SYNOPSIS
        Slaat de gegevens van één onderdeel op als JSON-bestand in de snapshotmap.
    .DESCRIPTION
        Elk onderdeel krijgt een eigen bestand (users.json, groups.json, ous.json, dns.json),
        zodat git diff meteen toont in welk onderdeel iets veranderd is.
        Het bestand is altijd een JSON-array, ook bij nul of één object.
        Er staat bewust geen datum in het bestand: anders zou Git bij elke run iets zien veranderen.
    .PARAMETER Path
        De snapshotmap (meestal $config.SnapshotPath). Wordt aangemaakt als ze niet bestaat.
    .PARAMETER Name
        Het onderdeel: users, groups, ous of dns. Dit wordt de bestandsnaam.
    .PARAMETER InputObject
        De gegevens die een exporter teruggaf (bijvoorbeeld de output van Get-ConfigTrailUser).
    .EXAMPLE
        $users = Get-ConfigTrailUser -Server $config.DomainController
        Save-ConfigTrailJson -Path $config.SnapshotPath -Name users -InputObject $users
    .EXAMPLE
        Save-ConfigTrailJson -Path $config.SnapshotPath -Name dns -InputObject $dns -WhatIf
    .OUTPUTS
        PSCustomObject met Name, Path (volledig pad van het bestand) en Count (aantal objecten).
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [Parameter(Mandatory)]
        [ValidateSet('users', 'groups', 'ous', 'dns')]
        [string]$Name,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$InputObject
    )

    $filePath = Join-Path -Path $Path -ChildPath "$Name.json"

    # -InputObject in plaats van de pipeline: zo blijft het altijd een array,
    # ook als er maar één of nul objecten zijn.
    # -Depth 5: de standaard is 2, dan zouden diepere gegevens afgekapt worden.
    $json = ConvertTo-Json -InputObject @($InputObject) -Depth 5

    if ($PSCmdlet.ShouldProcess($filePath, 'JSON-bestand schrijven')) {
        try {
            # De snapshotmap aanmaken als die nog niet bestaat.
            if (-not (Test-Path -Path $Path -PathType Container)) {
                Write-Verbose "Snapshotmap aanmaken: $Path"
                New-Item -Path $Path -ItemType Directory -Force -ErrorAction Stop | Out-Null
            }

            Set-Content -Path $filePath -Value $json -Encoding utf8NoBOM -ErrorAction Stop
            Write-Verbose "$($InputObject.Count) objecten geschreven naar $filePath"
        }
        catch {
            throw "Kon '$filePath' niet schrijven: $_"
        }
    }

    [PSCustomObject]@{
        Name  = $Name
        Path  = $filePath
        Count = $InputObject.Count
    }
}
