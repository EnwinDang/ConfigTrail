function Write-ConfigTrailLog {
    <#
    .SYNOPSIS
        Schrijft een regel met tijdstip en niveau naar het logbestand van vandaag.
    .PARAMETER Message
        De tekst die gelogd moet worden.
    .PARAMETER Level
        Het niveau van de melding: Info, Warning of Error. Standaard Info.
    .PARAMETER LogPath
        De map waarin de logbestanden staan (meestal $config.LogPath).
    .EXAMPLE
        Write-ConfigTrailLog -Message 'Snapshot gestart' -LogPath $config.LogPath
    .EXAMPLE
        Write-ConfigTrailLog -Message 'DNS-server onbereikbaar' -Level Error -LogPath $config.LogPath
    .OUTPUTS
        Geen. De functie schrijft alleen naar het logbestand.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message,

        [Parameter()]
        [ValidateSet('Info', 'Warning', 'Error')]
        [string]$Level = 'Info',

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$LogPath
    )

    # Eén logbestand per dag, bijvoorbeeld ConfigTrail_2026-12-07.log
    $fileName = 'ConfigTrail_{0}.log' -f (Get-Date -Format 'yyyy-MM-dd')
    $logFile = Join-Path -Path $LogPath -ChildPath $fileName

    # De regel die we wegschrijven, bijvoorbeeld: 2026-12-07 14:03:12 [Info] Snapshot gestart
    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line = "$timestamp [$Level] $Message"

    Write-Verbose $line

    try {
        # De logmap aanmaken als die nog niet bestaat.
        # -WhatIf:$false: ook tijdens een -WhatIf-test willen we loggen.
        if (-not (Test-Path -Path $LogPath -PathType Container)) {
            New-Item -Path $LogPath -ItemType Directory -Force -WhatIf:$false -ErrorAction Stop | Out-Null
        }

        Add-Content -Path $logFile -Value $line -Encoding utf8 -WhatIf:$false -ErrorAction Stop
    }
    catch {
        # Een mislukte logregel mag het hoofdwerk niet laten crashen.
        Write-Warning "Kon niet loggen naar '$logFile': $_"
    }
}
