BeforeAll {
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Private\Invoke-ConfigTrailGit.ps1')
}

Describe 'Invoke-ConfigTrailGit' {

    BeforeEach {
        # Elke test krijgt een eigen, lege map in TestDrive.
        $repoDir = Join-Path -Path $TestDrive -ChildPath ([guid]::NewGuid().ToString())
        New-Item -Path $repoDir -ItemType Directory | Out-Null
    }

    Context 'Met een echte git-repository' {

        BeforeEach {
            # Een lege repository aanmaken om tegen te testen.
            & git -C $repoDir init --quiet
        }

        It 'Geeft exit code 0 en de output terug' {
            $newFile = Join-Path -Path $repoDir -ChildPath 'users.json'
            Set-Content -Path $newFile -Value '[]'

            $result = Invoke-ConfigTrailGit -RepositoryPath $repoDir -Argument 'status', '--porcelain'

            $result.ExitCode | Should -Be 0
            $result.Output | Should -Contain '?? users.json'
        }

        It 'Geeft een lege output als er niets veranderd is' {
            $result = Invoke-ConfigTrailGit -RepositoryPath $repoDir -Argument 'status', '--porcelain'

            $result.Output.Count | Should -Be 0
        }

        It 'Bewaart het uitgevoerde commando als tekst' {
            $result = Invoke-ConfigTrailGit -RepositoryPath $repoDir -Argument 'status', '--porcelain'

            $result.Argument | Should -Be 'git status --porcelain'
        }
    }

    Context 'Als git een fout geeft' {

        It 'Gooit een fout met het commando en de exit code' {
            # Een map die geen git-repository is: git status geeft dan een fout.
            { Invoke-ConfigTrailGit -RepositoryPath $repoDir -Argument 'status' } |
                Should -Throw -ExpectedMessage "*git status*exit code*"
        }
    }

    Context 'Als de invoer niet klopt' {

        It 'Weigert een map die niet bestaat' {
            $missing = Join-Path -Path $TestDrive -ChildPath 'bestaat-niet'

            { Invoke-ConfigTrailGit -RepositoryPath $missing -Argument 'status' } | Should -Throw
        }

        It 'Gooit een duidelijke fout als git niet geïnstalleerd is' {
            Mock Get-Command { $null }

            { Invoke-ConfigTrailGit -RepositoryPath $repoDir -Argument 'status' } |
                Should -Throw -ExpectedMessage '*Git is niet gevonden*'
        }
    }
}
