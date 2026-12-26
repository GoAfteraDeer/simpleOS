#!/usr/bin/env bash
# 在 WSL 的 Ubuntu 24.04 中安装 myOS 开发工具链。
#
# 用法（在 Ubuntu 里、项目根目录下）：  bash scripts/setup-ubuntu.sh
#
# 说明：
#   - 使用 i686-linux-gnu-gcc 作为 32 位交叉编译器；
#     它和 gcc-multilib 冲突，不要同时安装。
#   - 如果 apt 下载慢，可以把 /etc/apt/sources.list.d/ubuntu.sources
#     里的 archive.ubuntu.com / security.ubuntu.com 换成国内镜像。

set -euo pipefail

sudo apt-get update
sudo apt-get install -y \
    build-essential \
    gcc-i686-linux-gnu \
    nasm \
    qemu-system-x86 \
    gdb \
    git \
    file \
    ca-certificates

echo
echo "工具链安装完成："
i686-linux-gnu-gcc --version | head -n 1
nasm -v
qemu-system-i386 --version | head -n 1
gdb --version | head -n 1
