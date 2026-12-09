# 명령 하나로 설치·업데이트 (Windows PowerShell 진입점). Git Bash 로 setup.sh 를 같은 옵션으로 실행한다.
# 사용: powershell -ExecutionPolicy Bypass -File setup.ps1 [--no-pull] [--yes] [--dry-run]
# Git Bash 찾는 순서: 1) git 설치 경로의 bin\bash.exe  2) PATH 의 bash (WSL 의 System32\bash.exe, WindowsApps 제외)
#                    3) 없으면 winget install Git.Git 을 묻는다 (--yes 면 묻지 않음). 설치 직후에만 기본 설치 폴더도 본다 (이 창의 PATH 미반영 대비)
# 종료 코드: setup.sh 의 종료 코드를 그대로 돌려준다.
$ErrorActionPreference = 'Stop'
$Setup = Join-Path $PSScriptRoot 'setup.sh'

function Find-GitBash([switch]$AfterInstall) {
    # 1) git 설치 경로: ...\Git\cmd\git.exe 또는 ...\Git\bin\git.exe → ...\Git\bin\bash.exe
    $git = Get-Command git -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($git) {
        $gitRoot = Split-Path (Split-Path $git.Source -Parent) -Parent
        $c = Join-Path $gitRoot 'bin\bash.exe'
        if (Test-Path $c) { return $c }
    }
    # 2) PATH 의 bash. WSL 의 bash.exe(System32, WindowsApps)는 Windows 경로를 못 읽으니 뺀다.
    foreach ($b in @(Get-Command bash -All -ErrorAction SilentlyContinue)) {
        if ($b.Source -notmatch '\\System32\\|\\WindowsApps\\') { return $b.Source }
    }
    # winget 으로 막 설치한 직후에만: 기본 설치 폴더 (이 창의 PATH 에는 아직 git 이 없다)
    if ($AfterInstall) {
        foreach ($c in @("$env:ProgramFiles\Git\bin\bash.exe", "$env:LOCALAPPDATA\Programs\Git\bin\bash.exe")) {
            if ($c -and (Test-Path $c)) { return $c }
        }
    }
    return $null
}

$bash = Find-GitBash
if (-not $bash) {
    Write-Host '  ! Git Bash(bash.exe)를 찾지 못했다.'
    $cmd = 'winget install --id Git.Git -e'
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host "  ! winget 없음 → https://git-scm.com/download/win 에서 Git 을 설치한 뒤 다시 실행"
        exit 1
    }
    $ans = 'n'
    if ($args -contains '--dry-run') { Write-Host "  [dry] $cmd"; exit 0 }
    if ($args -contains '--yes' -or $args -contains '-y') { $ans = 'y' }
    else { $ans = Read-Host "  ? 설치할까요: $cmd [y/N]" }
    if ($ans -notmatch '^(y|yes)$') { Write-Host "  ! 설치 안 함 → 나중에: $cmd"; exit 1 }
    & winget install --id Git.Git -e
    if ($LASTEXITCODE -ne 0) { Write-Host "  ! Git 설치 실패 (exit $LASTEXITCODE)"; exit $LASTEXITCODE }
    $bash = Find-GitBash -AfterInstall
    if (-not $bash) { Write-Host '  ! Git 은 설치됐지만 bash.exe 를 못 찾았다 → 새 PowerShell 창에서 다시 실행'; exit 1 }
}

Write-Host "  ✔ Git Bash: $bash"
& $bash ($Setup -replace '\\', '/') @args
exit $LASTEXITCODE
