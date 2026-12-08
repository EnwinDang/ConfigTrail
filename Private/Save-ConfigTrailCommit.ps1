Function Save-ConfigTrailCommit {
    <#
    .SYNOPSIS
        Commit alle wijzigingen in de snapshotrepository, maar alleen als er iets veranderd is.
    .DESCRIPTION
        Maakt de Git-repository aan als die nog niet bestaat (git init).
        Kijkt met git status --porcelain of er bestanden veranderd zijn.
        Is er niets veranderd, dan wordt er niet gecommit.
        Anders: git add --all en git commit, en de korte commit-ID wordt teruggegeven.
    .PARAMETER RepositoryPath
        De map van de snapshotrepository (meestal $config.SnapshotPath). Moet bestaan.
    .PARAMETER Message
        De commitboodschap. Standaard: "ConfigTrail snapshot" met datum en tijd.
    .EXAMPLE
        Save-ConfigTrailCommit -RepositoryPath $config.SnapshotPath -Verbose
    .EXAMPLE
        Save-ConfigTrailCommit -RepositoryPath $config.SnapshotPath -WhatIf
    .OUTPUTS
        PSCustomObject met Committed ($true/$false), CommitId (of $null) en ChangedFiles (lijst bestandsnamen).
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [ValidateScript({ Test-Path -Path $_ -PathType Container })]
        [string]$RepositoryPath,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$Message = "ConfigTrail snapshot $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
    )

    # Het resultaat dat we teruggeven. We vullen het aan naargelang wat er gebeurt.
    $result = [PSCustomObject]@{
        Committed    = $false
        CommitId     = $null
        ChangedFiles = @()
    }

    try {
        # Stap 1: de repository aanmaken als die nog niet bestaat.
        $gitFolder = Join-Path -Path $RepositoryPath -ChildPath '.git'
        if (-not (Test-Path -Path $gitFolder)) {
            if ($PSCmdlet.ShouldProcess($RepositoryPath, 'Git-repository aanmaken')) {
                Write-Verbose "Geen Git-repository gevonden, git init in $RepositoryPath"
                Invoke-ConfigTrailGit -RepositoryPath $RepositoryPath -Argument 'init', '--quiet' | Out-Null
            }
            else {
                # Met -WhatIf bestaat de repository niet, dus verder kijken heeft geen zin.
                return $result
            }
        }

        # Stap 2: kijken of er iets veranderd is. Lege output = niets veranderd.
        $status = Invoke-ConfigTrailGit -RepositoryPath $RepositoryPath -Argument 'status', '--porcelain'
        if ($status.Output.Count -eq 0) {
            Write-Verbose 'Geen wijzigingen gevonden, er wordt niet gecommit'
            return $result
        }

        # Elke regel ziet eruit als " M users.json" of "?? dns.json":
        # 2 tekens status, 1 spatie, dan de bestandsnaam. Vanaf positie 3 is het de naam.
        $changedFiles = @()
        foreach ($line in $status.Output) {
            $changedFiles += $line.Substring(3)
        }
        $result.ChangedFiles = $changedFiles
        Write-Verbose "$($changedFiles.Count) gewijzigde bestanden: $($changedFiles -join ', ')"

        # Stap 3: alles toevoegen en committen.
        if ($PSCmdlet.ShouldProcess($RepositoryPath, "$($changedFiles.Count) gewijzigde bestanden committen")) {
            Invoke-ConfigTrailGit -RepositoryPath $RepositoryPath -Argument 'add', '--all' | Out-Null

            # -c user.name/user.email: een vaste naam voor de commit. Zo werkt het ook als de
            # Scheduled Task draait onder een account zonder Git-instellingen (bv. SYSTEM).
            $commitArguments = @(
                '-c', 'user.name=ConfigTrail'
                '-c', 'user.email=configtrail@localhost'
                'commit', '--quiet', '-m', $Message
            )
            Invoke-ConfigTrailGit -RepositoryPath $RepositoryPath -Argument $commitArguments | Out-Null

            # De korte ID van de nieuwe commit ophalen, bijvoorbeeld "a1b2c3d".
            $head = Invoke-ConfigTrailGit -RepositoryPath $RepositoryPath -Argument 'rev-parse', '--short', 'HEAD'

            $result.Committed = $true
            $result.CommitId = $head.Output[0]
            Write-Verbose "Commit $($result.CommitId) gemaakt: $Message"
        }
    }
    catch {
        throw "Commit in '$RepositoryPath' mislukt: $_"
    }

    return $result
}
