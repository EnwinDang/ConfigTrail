BeforeAll {
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Exporters\Get-ConfigTrailOU.ps1')

    # Placeholder voor de Mac, waar de ActiveDirectory-module ontbreekt.
    if (-not (Get-Command -Name 'Get-ADOrganizationalUnit' -ErrorAction SilentlyContinue)) {
        function Get-ADOrganizationalUnit { param($Filter, $Server, $Properties) }
    }
}

Describe 'Get-ConfigTrailOU' {

    Context 'Als AD OUs teruggeeft' {

        BeforeEach {
            Mock Get-ADOrganizationalUnit {
                [PSCustomObject]@{
                    Name                            = 'Users'
                    DistinguishedName               = 'OU=Users,DC=configtrail,DC=local'
                    ProtectedFromAccidentalDeletion = $true
                    ObjectGUID                      = [guid]::NewGuid()
                }
                [PSCustomObject]@{
                    Name                            = 'Groups'
                    DistinguishedName               = 'OU=Groups,DC=configtrail,DC=local'
                    ProtectedFromAccidentalDeletion = $false
                    ObjectGUID                      = [guid]::NewGuid()
                }
            }
        }

        It 'Geeft één object per OU terug, gesorteerd op DistinguishedName' {
            $result = Get-ConfigTrailOU -Server 'dc01'
            $result.Count | Should -Be 2
            $result[0].Name | Should -Be 'Groups'
            $result[1].Name | Should -Be 'Users'
        }

        It 'Bevat alleen de vaste eigenschappen' {
            $result = Get-ConfigTrailOU -Server 'dc01'
            $result[0].PSObject.Properties.Name | Should -Be @('Name', 'DistinguishedName', 'ProtectedFromAccidentalDeletion')
        }

        It 'Vraagt ProtectedFromAccidentalDeletion extra op' {
            Get-ConfigTrailOU -Server 'dc01'
            Should -Invoke Get-ADOrganizationalUnit -Times 1 -Exactly -ParameterFilter {
                $Server -eq 'dc01' -and $Properties -contains 'ProtectedFromAccidentalDeletion'
            }
        }
    }

    Context 'Als AD een fout geeft' {

        It 'Gooit een duidelijke fout met de servernaam' {
            Mock Get-ADOrganizationalUnit { throw 'Server onbereikbaar' }
            { Get-ConfigTrailOU -Server 'dc01' } | Should -Throw -ExpectedMessage '*dc01*'
        }
    }
}
