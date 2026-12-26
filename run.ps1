# 用 QEMU 运行 build\os.img
#
# 用法（在 os-from-scratch 目录下）：  .\run.ps1
#
# 如果 QEMU 不在 PATH 里，可以把它的目录放到环境变量 QEMU_DIR，
# 例如：$env:QEMU_DIR = 'C:\Program Files\qemu'

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$image = Join-Path $root 'build\os.img'
if (-not (Test-Path $image)) {
    throw "还没构建。请先运行 .\build.ps1"
}

# 找 QEMU：PATH -> $env:QEMU_DIR -> 常见安装位置
$qemu = $null
$cmd = Get-Command qemu-system-i386 -ErrorAction SilentlyContinue
if ($cmd) {
    $qemu = $cmd.Source
} else {
    $candidates = @()
    if ($env:QEMU_DIR) { $candidates += (Join-Path $env:QEMU_DIR 'qemu-system-i386.exe') }
    $candidates += @(
        'C:\Program Files\qemu\qemu-system-i386.exe',
        (Join-Path $root 'tools\qemu\qemu-system-i386.exe')
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { $qemu = $c; break }
    }
}
if (-not $qemu) {
    # Windows 侧没装 QEMU 时，改用 WSL 里装好的 qemu-system-i386
    $wsl = Get-Command wsl -ErrorAction SilentlyContinue
    if ($wsl) {
        Write-Host "未找到 Windows 版 QEMU，改用 WSL 中的 QEMU 启动..." -ForegroundColor Yellow
        & wsl --cd $root -- qemu-system-i386 -m 32 -drive "file=build/os.img,format=raw,if=floppy" -boot a -no-reboot
        exit $LASTEXITCODE
    }
    throw "找不到 qemu-system-i386。请在 WSL（Ubuntu）里运行 make run，或安装 Windows 版 QEMU：winget install SoftwareFreedomConservancy.QEMU"
}

# -fda：作为软盘启动；-drive 指定原始镜像格式
& $qemu -m 32 -drive "file=$image,format=raw,if=floppy" -boot a -no-reboot
