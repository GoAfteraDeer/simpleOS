# 构建 myOS 启动镜像：
#   boot\boot.asm    --(NASM)-->  build\boot.bin    (512 字节，读取 Stage 2)
#   boot\stage2.asm  --(NASM)-->  build\stage2.bin  (512 字节，进入 32 位保护模式)
#   build\boot.bin + build\stage2.bin + 补零到 1.44MB -> build\os.img
#
# 用法（在 os-from-scratch 目录下）：  .\build.ps1

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$buildDir = Join-Path $root 'build'
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null

# 找到 NASM：优先用项目自带的，其次用 PATH 里的
$nasm = Join-Path $root 'tools\nasm-2.16.03\nasm.exe'
if (-not (Test-Path $nasm)) {
    $cmd = Get-Command nasm -ErrorAction SilentlyContinue
    if (-not $cmd) {
        throw "找不到 NASM。请运行 tools\install-tools.ps1 或把 nasm 加入 PATH。"
    }
    $nasm = $cmd.Source
}

$bootAsm   = Join-Path $root 'boot\boot.asm'
$bootBin   = Join-Path $buildDir 'boot.bin'
$stage2Asm = Join-Path $root 'boot\stage2.asm'
$stage2Bin = Join-Path $buildDir 'stage2.bin'
$image     = Join-Path $buildDir 'os.img'

# 1. 汇编启动扇区和 Stage 2
& $nasm -f bin $bootAsm -o $bootBin -l (Join-Path $buildDir 'boot.lst')
if ($LASTEXITCODE -ne 0) { throw "NASM 汇编 boot.asm 失败" }

& $nasm -f bin $stage2Asm -o $stage2Bin -l (Join-Path $buildDir 'stage2.lst')
if ($LASTEXITCODE -ne 0) { throw "NASM 汇编 stage2.asm 失败" }

# 2. 检查两个扇区：都必须是 512 字节，启动扇区末尾要有 0x55 0xAA
$bootBytes = [System.IO.File]::ReadAllBytes($bootBin)
if ($bootBytes.Length -ne 512) { throw "启动扇区大小应为 512，实际为 $($bootBytes.Length)" }
if ($bootBytes[510] -ne 0x55 -or $bootBytes[511] -ne 0xAA) { throw "缺少启动签名 0x55 0xAA" }

$stage2Bytes = [System.IO.File]::ReadAllBytes($stage2Bin)
if ($stage2Bytes.Length -ne 512) { throw "Stage 2 大小应为 512，实际为 $($stage2Bytes.Length)" }

# 3. 制作 1.44MB 软盘镜像：
#    偏移 0    : 启动扇区
#    偏移 512  : Stage 2（CHS 第 2 扇区 / LBA 1）
#    其余补零
$floppySize = 1474560
$imgBytes = New-Object byte[] $floppySize
[System.Array]::Copy($bootBytes, 0, $imgBytes, 0, 512)
[System.Array]::Copy($stage2Bytes, 0, $imgBytes, 512, 512)
[System.IO.File]::WriteAllBytes($image, $imgBytes)

Write-Host "构建完成：" -ForegroundColor Green
Write-Host "  启动扇区:  $bootBin ($($bootBytes.Length) 字节，签名 OK)"
Write-Host "  Stage 2:   $stage2Bin ($($stage2Bytes.Length) 字节)"
Write-Host "  磁盘镜像:  $image ($floppySize 字节)"
Write-Host "  下一步:    .\run.ps1"
