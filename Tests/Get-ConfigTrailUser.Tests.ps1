BeforeAll {
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Exporters\Get-ConfigTrailUser.ps1')

    # Placeholder: op de Mac bestaat de ActiveDirectory-module niet.
    # Pester kan alleen een commando mocken dat bestaat.
    if (-not (Get-Command -Name 'Get-ADUser' -ErrorAction SilentlyContinue)) {
        function Get-ADUser { param($Filter, $Server, $Properties) }
    }
}

Describe 'Get-ConfigTrailUser' {

    Context 'Als AD gebruikers teruggeeft' {

        BeforeEach {
            # Bewust in omgekeerde volgorde en met een extra eigenschap (LastLogonDate).
            Mock Get-ADUser {
                [PSCustomObject]@{
                    SamAccountName    = 'zoe'
                    Name              = 'Zoe Peeters'
                    UserPrincipalName = 'zoe@configtrail.local'
                    Enabled           = $false
                    DistinguishedName = 'CN=Zoe Peeters,OU=Users,DC=configtrail,DC=local'
                    LastLogonDate     = Get-Date
                }
                [PSCustomObject]@{
                    SamAccountName    = 'adam'
                    Name              = 'Adam Janssens'
                    UserPrincipalName = 'adam@configtrail.local'
                    Enabled           = $true
                    DistinguishedName = 'CN=Adam Janssens,OU=Users,DC=configtrail,DC=local'
                    LastLogonDate     = Get-Date
                }
            }
        }

        It 'Geeft één object per gebruiker terug' {
            $result = Get-ConfigTrailUser -Server 'dc01'
            $result.Count | Should -Be 2
        }

        It 'Sorteert op SamAccountName' {
            $result = Get-ConfigTrailUser -Server 'dc01'
            $result[0].SamAccountName | Should -Be 'adam'
            $result[1].SamAccountName | Should -Be 'zoe'
        }

        It 'Bevat alleen de vaste eigenschappen, zonder LastLogonDate' {
            $result = Get-ConfigTrailUser -Server 'dc01'
            $names = $result[0].PSObject.Properties.Name
            $names | Should -Be @('SamAccountName', 'Name', 'UserPrincipalName', 'Enabled', 'DistinguishedName')
        }

        It 'Vraagt de gebruikers op bij de opgegeven server' {
            Get-ConfigTrailUser -Server 'dc01'
            Should -Invoke Get-ADUser -Times 1 -Exactly -ParameterFilter { $Server -eq 'dc01' }
        }
    }

    Context 'Als AD een fout geeft' {

        It 'Gooit een duidelijke fout met de servernaam' {
            Mock Get-ADUser { throw 'Server onbereikbaar' }
            { Get-ConfigTrailUser -Server 'dc01' } | Should -Throw -ExpectedMessage "*dc01*"
        }
    }

    Context 'Als er geen gebruikers zijn' {

        It 'Geeft niets terug en crasht niet' {
            Mock Get-ADUser { }
            $result = Get-ConfigTrailUser -Server 'dc01'
            $result | Should -BeNullOrEmpty
        }
    }
}
