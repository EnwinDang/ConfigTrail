Function New-ConfigTrailSnapshot {
    <#
    .SYNOPSIS
        Maakt een snapshot van AD en DNS en commit die in Git als er iets veranderd is.
    .DESCRIPTION
        Leest de configuratie, roept voor elk onderdeel uit Components de juiste exporter aan,
        schrijft het resultaat als JSON naar de snapshotmap en commit de wijzigingen.
        Als één onderdeel faalt (bv. de DNS-server is onbereikbaar), wordt dat gelogd en
        overgeslagen. Het oude JSON-bestand van dat onderdeel blijft dan staan, zodat het
        niet lijkt alsof alles verwijderd is. De andere onderdelen gaan gewoon door.
    .PARAMETER ConfigPath
        Pad naar het configuratiebestand. Standaard: config.psd1 in de modulemap.
    .EXAMPLE
        New-ConfigTrailSnapshot -Verbose
    .EXAMPLE
        New-ConfigTrailSnapshot -ConfigPath 'C:\ConfigTrail\config.psd1' -WhatIf
    .OUTPUTS
        PSCustomObject met Committed, CommitId, ChangedFiles, Components (aantal objecten per onderdeel)
        en Failed (onderdelen die mislukt zijn).
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter()]
        [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
        [string]$ConfigPath
    )

    # Stap 1: configuratie inlezen.
    # Alleen -Path doorgeven als de gebruiker -ConfigPath opgaf, anders geldt de standaard.
    $configParameters = @{}
    if ($PSBoundParameters.ContainsKey('ConfigPath')) {
        $configParameters['Path'] = $ConfigPath
    }
    $config = Get-ConfigTrailConfig @configParameters

    $logPath = $config.LogPath
    $snapshotPath = $config.SnapshotPath

    # Met -WhatIf wordt er niets opgeslagen. Dat zetten we vooraan elke logregel,
    # zodat het log niet beweert dat er iets opgeslagen of gecommit is.
    $logPrefix = ''
    if ($WhatIfPreference) {
        $logPrefix = '[WhatIf] '
    }

    Write-ConfigTrailLog -Message "${logPrefix}Snapshot gestart ($($config.Components -join ', '))" -LogPath $logPath

    # Stap 2: elk onderdeel exporteren en als JSON opslaan.
    $componentResults = @()
    $failed = @()
    $total = $config.Components.Count
    $counter = 0

    foreach ($component in $config.Components) {
        $counter++
        $percent = ($counter / $total) * 100
        Write-Progress -Activity 'Snapshot maken' -Status $component -PercentComplete $percent

        try {
            # @(...) rond de exporter: zo is het altijd een lijst, ook als er niets terugkomt.
            switch ($component) {
                'Users' {
                    $data = @(Get-ConfigTrailUser -Server $config.DomainController)
                    $fileName = 'users'
                }
                'Groups' {
                    $data = @(Get-ConfigTrailGroup -Server $config.DomainController)
                    $fileName = 'groups'
                }
                'OUs' {
                    $data = @(Get-ConfigTrailOU -Server $config.DomainController)
                    $fileName = 'ous'
                }
                'DNS' {
                    $data = @(Get-ConfigTrailDns -Server $config.DnsServer -ZoneName $config.DnsZones)
                    $fileName = 'dns'
                }
                default {
                    throw "Onbekend onderdeel '$component' in Components (geldig: Users, Groups, OUs, DNS)."
                }
            }

            $saved = Save-ConfigTrailJson -Path $snapshotPath -Name $fileName -InputObject $data

            $componentResults += [PSCustomObject]@{
                Component = $component
                Count     = $saved.Count
            }
            Write-ConfigTrailLog -Message "${logPrefix}${component}: $($saved.Count) objecten opgeslagen" -LogPath $logPath
        }
        catch {
            # Dit onderdeel overslaan, maar de andere wel nog doen.
            $failed += $component
            Write-ConfigTrailLog -Message "${logPrefix}${component} mislukt: $_" -Level Error -LogPath $logPath
            Write-Warning "${component} overgeslagen: $_"
        }
    }

    Write-Progress -Activity 'Snapshot maken' -Completed

    # Stap 3: committen (alleen als er iets veranderd is, dat regelt Save-ConfigTrailCommit).
    $commit = [PSCustomObject]@{
        Committed    = $false
        CommitId     = $null
        ChangedFiles = @()
    }

    # De snapshotmap bestaat nog niet als er nog nooit iets geschreven is (bv. eerste keer met -WhatIf).
    if (Test-Path -Path $snapshotPath -PathType Container) {
        try {
            $commit = Save-ConfigTrailCommit -RepositoryPath $snapshotPath
        }
        catch {
            Write-ConfigTrailLog -Message "${logPrefix}Commit mislukt: $_" -Level Error -LogPath $logPath
            throw
        }
    }
    else {
        Write-Verbose "Snapshotmap $snapshotPath bestaat niet, er valt niets te committen"
    }

    if ($commit.Committed) {
        $message = "Commit $($commit.CommitId): $($commit.ChangedFiles -join ', ')"
    }
    else {
        $message = 'Geen wijzigingen, niet gecommit'
    }
    Write-ConfigTrailLog -Message "${logPrefix}Snapshot klaar. $message" -LogPath $logPath
    Write-Verbose $message

    [PSCustomObject]@{
        Committed    = $commit.Committed
        CommitId     = $commit.CommitId
        ChangedFiles = $commit.ChangedFiles
        Components   = $componentResults
        Failed       = $failed
    }
}
