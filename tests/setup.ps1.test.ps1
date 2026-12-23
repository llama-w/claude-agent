# setup.ps1 실행 테스트 (Windows PowerShell 5.1). 실제 ~/.claude 와 winget 은 쓰지 않는다:
#   CLAUDE_HOME=임시 폴더, PATH=가짜 winget·가짜 WSL bash 만 있는 임시 폴더.
# 사용: powershell -ExecutionPolicy Bypass -File tests\setup.ps1.test.ps1
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Root = Split-Path $PSScriptRoot -Parent
$Ps1 = Join-Path $Root 'setup.ps1'
$PsExe = Join-Path $PSHOME 'powershell.exe'
$Tmp = Join-Path ([IO.Path]::GetTempPath()) ('setup-ps1-' + [Guid]::NewGuid().ToString('N'))
$Log = Join-Path $Tmp 'calls.log'
$SysPath = $env:PATH
$OldHome = $env:CLAUDE_HOME
$script:fail = 0

function Check([string]$name, [bool]$cond) {
    if ($cond) { Write-Host "  ok   $name" }
    else { Write-Host "  FAIL ${name}: rc=$script:rc`n$script:out"; $script:fail = 1 }
}
# Run <PATH> <옵션...> : 표준 입력은 비워서 설치 질문에 답하지 않는다 (= N)
function Run([string]$path, [string[]]$opts) {
    Remove-Item $Log -ErrorAction SilentlyContinue
    $env:PATH = $path
    try { $script:out = (@() | & $PsExe -NoProfile -ExecutionPolicy Bypass -File $Ps1 @opts 2>&1 | Out-String); $script:rc = $LASTEXITCODE }
    finally { $env:PATH = $SysPath }
}
function Fake([string]$dir, [string]$name, [int]$code) {
    New-Item -ItemType Directory -Force $dir | Out-Null
    Set-Content -Encoding ASCII (Join-Path $dir "$name.cmd") "@echo off`r`necho $name %*>>`"$Log`"`r`nexit /b $code"
}
function Calls { if (Test-Path $Log) { (Get-Content $Log) -join "`n" } else { '' } }

try {
    # WSL 의 bash 처럼 경로에 \System32\ 가 있는 bash. 불리면 calls.log 에 남는다.
    $wsl = Join-Path $Tmp 'System32'; Fake $wsl 'bash' 0
    $wgOk = Join-Path $Tmp 'winget-ok'; Fake $wgOk 'winget' 0
    $wgBad = Join-Path $Tmp 'winget-bad'; Fake $wgBad 'winget' 7
    $claudeHome = Join-Path $Tmp 'home'
    $env:CLAUDE_HOME = $claudeHome -replace '\\', '/'

    Run $SysPath @('--dry-run', '--no-pull')
    Check 'ps1_dry_run' ($rc -eq 0 -and -not (Test-Path $claudeHome))

    Run "$wsl;$SysPath" @('--no-pull')
    Check 'ps1_installs' ($rc -eq 0 -and (Test-Path "$claudeHome\agents\chief.md") -and (Test-Path "$claudeHome\CLAUDE.md"))
    Check 'ps1_uses_git_bash_not_wsl' ($out -match 'Git Bash: .*\\bin\\bash\.exe' -and -not (Calls))

    Run $SysPath @('--force')
    Check 'ps1_passes_exit_code' ($rc -eq 2)

    # 여기부터 PATH 에 git 이 없다
    Run "$wsl;$wgOk" @('--dry-run')
    Check 'ps1_no_git_dry_run' ($rc -eq 0 -and $out -match '\[dry\] winget install --id Git\.Git -e' -and -not (Calls))

    Run $wsl @('--yes')
    Check 'ps1_no_git_no_winget' ($rc -eq 1 -and $out -match 'git-scm\.com' -and -not (Calls))

    Run "$wsl;$wgBad" @('--yes')
    Check 'ps1_winget_fail_exit_code' ($rc -eq 7 -and (Calls) -eq 'winget install --id Git.Git -e')

    # 설치 직후 기본 설치 폴더의 bash 를 찾아 setup.sh 를 부른다 (모르는 옵션의 exit 2 로 setup.sh 까지 갔는지 본다)
    if (Test-Path "$env:ProgramFiles\Git\bin\bash.exe") {
        Run "$wsl;$wgOk" @('--yes', '--force')
        Check 'ps1_after_install_finds_bash' ($rc -eq 2 -and (Calls) -eq 'winget install --id Git.Git -e')
    } else { Write-Host '  skip ps1_after_install_finds_bash (기본 폴더에 Git 없음)' }
}
finally {
    $env:CLAUDE_HOME = $OldHome
    Remove-Item -Recurse -Force $Tmp -ErrorAction SilentlyContinue
}
if ($script:fail) { Write-Host '실패 있음'; exit 1 }
Write-Host '전부 통과'
