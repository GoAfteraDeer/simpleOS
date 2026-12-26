# 下载本项目需要的便携工具（只下载 NASM，约 0.5MB，解压到 tools\ 下）
# 用法（在 os-from-scratch 目录下）：  tools\install-tools.ps1
#
# QEMU（约 190MB 的安装包）请自行安装：
#   winget install SoftwareFreedomConservancy.QEMU
# 或从 https://qemu.weilnetz.de/w64/ 下载安装

$ErrorActionPreference = 'Stop'
$toolsDir = $PSScriptRoot
$nasmDir = Join-Path $toolsDir 'nasm-2.16.03'
if (Test-Path (Join-Path $nasmDir 'nasm.exe')) {
    Write-Host "NASM 已存在：$nasmDir" -ForegroundColor Green
    exit 0
}

$zip = Join-Path $toolsDir 'nasm.zip'
$url = 'https://www.nasm.us/pub/nasm/releasebuilds/2.16.03/win64/nasm-2.16.03-win64.zip'
Write-Host "下载 NASM：$url"
Invoke-WebRequest -Uri $url -OutFile $zip
Expand-Archive -Path $zip -DestinationPath $toolsDir -Force
Remove-Item $zip -Force
Write-Host "NASM 已安装到：$nasmDir" -ForegroundColor Green
