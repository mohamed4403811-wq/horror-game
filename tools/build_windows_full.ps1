[CmdletBinding()]
param(
    [string]$GodotExe = "",
    [ValidateSet("4k")]
    [string]$Resolution = "4k",
    [ValidateSet("png")]
    [string]$TextureFormat = "png",
    [ValidateSet("3")]
    [int]$Variants = 3,
    [ValidateRange(0, 100)]
    [int]$ExtraModels = 20,
    [switch]$SkipDownload
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
Set-Location $RepoRoot

if (-not (Get-Command py -ErrorAction SilentlyContinue)) {
    throw "Python launcher 'py' was not found."
}
if ([string]::IsNullOrWhiteSpace($GodotExe)) {
    $LocalGodot = Join-Path $RepoRoot "Godot_v4.8-stable_win64.exe"
    if (Test-Path $LocalGodot) {
        $GodotExe = $LocalGodot
    } else {
        $Candidates = @("Godot_v4.8-stable_win64.exe", "godot4", "godot")
        foreach ($Candidate in $Candidates) {
            $Found = Get-Command $Candidate -ErrorAction SilentlyContinue
            if ($Found) {
                $GodotExe = $Found.Source
                break
            }
        }
    }
}
if ([string]::IsNullOrWhiteSpace($GodotExe) -or -not (Test-Path $GodotExe)) {
    throw "Godot 4.8 executable was not found. Pass -GodotExe C:\path\to\Godot_v4.8-stable_win64.exe"
}

$PythonImports = @("numpy", "PIL", "arabic_reshaper", "bidi")
foreach ($Module in $PythonImports) {
    & py -c "import $Module" 2>$null
    if ($LASTEXITCODE -ne 0) {
        $Package = switch ($Module) {
            "PIL" { "pillow" }
            "bidi" { "python-bidi" }
            default { $Module }
        }
        Write-Host "Installing Python dependency: $Package"
        & py -m pip install --upgrade $Package
        if ($LASTEXITCODE -ne 0) { throw "Failed to install $Package" }
    }
}

$BrandingIcon = Join-Path $RepoRoot "assets\branding\ward9_icon.ico"
if (-not (Test-Path $BrandingIcon)) {
    & py tools\generate_branding_assets.py
    if ($LASTEXITCODE -ne 0) { throw "Branding asset generation failed" }
}

if (-not $SkipDownload) {
    & py tools\fetch_hd_assets.py --resolution $Resolution --texture-format $TextureFormat --variants $Variants --extra-models $ExtraModels
    if ($LASTEXITCODE -ne 0) { throw "HD asset fetch failed" }
    & py tools\generate_hd_decals.py
    if ($LASTEXITCODE -ne 0) { throw "HD decal generation failed" }
}

$GdIgnore = Join-Path $RepoRoot "assets\hd\.gdignore"
if (Test-Path $GdIgnore) {
    throw "Remove assets/hd/.gdignore; it disables Godot resource discovery."
}

& $GodotExe --headless --editor --import
if ($LASTEXITCODE -ne 0) { throw "Godot import failed" }

$VerifyScripts = Get-ChildItem -Path (Join-Path $RepoRoot "tools") -Filter "verify_phase*.gd" -File
foreach ($VerifyScript in $VerifyScripts) {
    Write-Host "Running $($VerifyScript.Name)"
    & $GodotExe --headless --verbose --path $RepoRoot --script $VerifyScript.FullName
    if ($LASTEXITCODE -ne 0) { throw "$($VerifyScript.Name) failed" }
}

& $GodotExe --headless --path . --script res://tools/verify_hd_pack.gd
if ($LASTEXITCODE -ne 0) { throw "HD pack verification failed" }

New-Item -ItemType Directory -Force -Path (Join-Path $RepoRoot "Build") | Out-Null
& $GodotExe --headless --export-release "Windows Desktop" ".\Build\WARD9.exe"
if ($LASTEXITCODE -ne 0) { throw "Windows export failed" }

$GuideSource = Join-Path $RepoRoot "HOW_TO_PLAY_WARD9.txt"
$GuideDestination = Join-Path $RepoRoot "Build\HOW_TO_PLAY_WARD9.txt"
if (-not (Test-Path $GuideDestination)) {
    if (-not (Test-Path $GuideSource)) { throw "Player guide not found: $GuideSource" }
    Copy-Item -Path $GuideSource -Destination $GuideDestination
}

$ExePath = Join-Path $RepoRoot "Build\WARD9.exe"
$PckPath = Join-Path $RepoRoot "Build\WARD9.pck"
foreach ($OutputPath in @($ExePath, $PckPath)) {
    if (Test-Path $OutputPath) {
        $SizeGiB = (Get-Item $OutputPath).Length / 1GB
        Write-Host ("{0}: {1:N3} GiB" -f $OutputPath, $SizeGiB)
    } else {
        Write-Warning "Output not found: $OutputPath"
    }
}
