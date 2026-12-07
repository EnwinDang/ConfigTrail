function Get-ConfigTrailUser {
    <#
    .SYNOPSIS
        Haalt alle AD-gebruikers op en geeft per gebruiker de vaste set eigenschappen terug.
    .DESCRIPTION
        Bewust alleen eigenschappen die niet vanzelf veranderen. LastLogonDate en
        dergelijke laten we weg, anders zou elke snapshot een Git-commit opleveren.
        De lijst wordt gesorteerd op SamAccountName zodat de JSON-diff stabiel blijft.
    .PARAMETER Server
        De domeincontroller die we bevragen (meestal $config.DomainController).
    .EXAMPLE
        $users = Get-ConfigTrailUser -Server $config.DomainController -Verbose
    .OUTPUTS
        PSCustomObject per gebruiker: SamAccountName, Name, UserPrincipalName, Enabled, DistinguishedName.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Server
    )

    Write-Verbose "Gebruikers ophalen van $Server"
    try {
        $adUsers = Get-ADUser -Filter * -Server $Server -ErrorAction Stop
    }
    catch {
        throw "Kon gebruikers niet ophalen van '$Server': $_"
    }

    # Sorteren zodat de volgorde in de JSON altijd dezelfde is.
    $adUsers = @($adUsers | Sort-Object -Property SamAccountName)
    $total = $adUsers.Count
    $counter = 0

    $result = foreach ($user in $adUsers) {
        $counter++
        $percent = ($counter / $total) * 100
        Write-Progress -Activity 'Gebruikers exporteren' -Status $user.SamAccountName -PercentComplete $percent

        [PSCustomObject]@{
            SamAccountName    = $user.SamAccountName
            Name              = $user.Name
            UserPrincipalName = $user.UserPrincipalName
            Enabled           = $user.Enabled
            DistinguishedName = $user.DistinguishedName
        }
    }

    Write-Progress -Activity 'Gebruikers exporteren' -Completed
    Write-Verbose "$total gebruikers opgehaald"
    return $result
}
