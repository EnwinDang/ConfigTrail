function Get-ConfigTrailGroup {
    <#
    .SYNOPSIS
        Haalt alle AD-groepen op, met hun leden.
    .DESCRIPTION
        De leden komen uit de eigenschap Member van de groep (DistinguishedNames).
        Zo is er maar één AD-aanroep nodig in plaats van één per groep.
        Groepen en leden worden gesorteerd zodat de JSON-diff stabiel blijft.
    .PARAMETER Server
        De domeincontroller die we bevragen (meestal $config.DomainController).
    .EXAMPLE
        $groups = Get-ConfigTrailGroup -Server $config.DomainController -Verbose
    .OUTPUTS
        PSCustomObject per groep: Name, SamAccountName, GroupScope, GroupCategory, DistinguishedName, Members.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Server
    )

    Write-Verbose "Groepen ophalen van $Server"
    try {
        $adGroups = Get-ADGroup -Filter * -Server $Server -Properties Member -ErrorAction Stop
    }
    catch {
        throw "Kon groepen niet ophalen van '$Server': $_"
    }

    $adGroups = @($adGroups | Sort-Object -Property SamAccountName)
    $total = $adGroups.Count
    $counter = 0

    $result = foreach ($group in $adGroups) {
        $counter++
        $percent = ($counter / $total) * 100
        Write-Progress -Activity 'Groepen exporteren' -Status $group.SamAccountName -PercentComplete $percent

        # Leden sorteren; @() geeft een lege lijst als de groep geen leden heeft.
        $members = @($group.Member | Sort-Object)

        [PSCustomObject]@{
            Name              = $group.Name
            SamAccountName    = $group.SamAccountName
            GroupScope        = [string]$group.GroupScope
            GroupCategory     = [string]$group.GroupCategory
            DistinguishedName = $group.DistinguishedName
            Members           = $members
        }
    }

    Write-Progress -Activity 'Groepen exporteren' -Completed
    Write-Verbose "$total groepen opgehaald"
    return $result
}
