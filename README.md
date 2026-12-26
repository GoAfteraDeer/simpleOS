# myOS：从零开始写一个操作系统

这是一个真正“从 0 开始”的操作系统项目：不使用现成内核、不依赖 GRUB，从一条 512 字节的启动扇区出发，一步步做出能在 QEMU 里运行的小型操作系统。

**当前进度：Stage 1 已完成** —— 两阶段引导：启动扇区用 `INT 13h` 读取 Stage 2，Stage 2 打开 A20、加载 GDT，进入 32 位保护模式并直接向 VGA 显存写入 `Hello from 32-bit protected mode!`。

---

## 1. 为什么从启动扇区开始？

在 x86 上，按下电源键之后发生的事大致是：

1. 主板固件（BIOS/UEFI）上电自检（POST）；
2. 传统 BIOS 找到启动盘，把**第一个扇区（512 字节）**读入内存物理地址 `0x7C00`；
3. 检查这个扇区最后两字节是不是 `0x55 0xAA`（也就是小端的 `0xAA55` 启动签名）；
4. CPU 此时仍处于 **16 位实模式**，只能访问 1MB 内存；
5. BIOS 跳到 `0x7C00`，开始执行我们的代码 —— 这就是“操作系统”的第一条指令。

所以，最小可行的操作系统只需要 **512 字节**。理解了这 512 字节，后面所有的引导加载器、保护模式、内核，都只是在这上面继续加东西。

> 本项目的路线是传统的 x86 Legacy BIOS + MBR 启动，最容易上手，也最贴近 OSDev 上的经典教程。现代电脑大多是 UEFI，等理解原理后再迁移会轻松得多。

## 2. 30 秒上手

需要 Linux 环境（或 Windows + WSL2），并安装 NASM、GNU Make、QEMU（`qemu-system-i386`）；从 Stage 2 开始还需要 32 位 C 交叉编译器。Ubuntu 上可以直接运行 `bash scripts/setup-ubuntu.sh` 安装工具链。

```bash
cd /path/to/os-from-scratch   # 换成你的项目目录
make                          # 构建 build/os.img
make run                      # 用 QEMU 启动（WSL2 需要 WSLg 才能显示窗口）
```

**启动成功后**会弹出一个 QEMU 窗口，80×25 文本模式下显示

```
Hello from 32-bit protected mode!
```

然后画面停住（CPU 在 `hlt` 里休眠）。关闭 QEMU 窗口即可退出。

- 看不到窗口时，用 `make run-curses` 在终端里启动。
- `make toolchain-check` 检查交叉编译器、NASM、QEMU 是否就绪；`make clean` 删除构建产物。

如果更想不经过 WSL、直接在 Windows 上构建和运行：

```powershell
# 在 os-from-scratch 目录下
powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\run.ps1
```

- `build.ps1` 用项目里的 NASM 构建 boot 和 Stage 2，并自动检查两个 512 字节扇区及启动签名。
- `run.ps1` 如果找不到 Windows 版 QEMU，会自动尝试通过 WSL 启动 QEMU。
- 确实需要 Windows 原生 QEMU 时：`winget install --id SoftwareFreedomConservancy.QEMU -e`，或从 <https://qemu.weilnetz.de/w64/> 下载。

## 3. 项目结构

```
os-from-scratch/
├─ boot/
│  ├─ boot.asm              # Stage 1：启动扇区，用 INT 13h 读取 Stage 2
│  └─ stage2.asm            # Stage 1：A20、GDT、32 位保护模式
├─ Makefile                 # WSL/Linux：make / make run / make run-curses
├─ build.ps1                # Windows：一键构建
├─ run.ps1                  # Windows：启动 QEMU（无 Windows QEMU 时走 WSL）
├─ scripts/
│  └─ setup-ubuntu.sh       # 在 Ubuntu 中重装工具链（可选）
├─ build/                   # 生成物（boot.bin / stage2.bin / os.img / *.lst）
└─ tools/
   ├─ install-tools.ps1     # 重新下载 NASM（可选）
   └─ nasm-2.16.03/         # 便携版 NASM（Windows 用）
```

`build/boot.lst` 和 `build/stage2.lst` 是汇编器生成的清单文件，左边是偏移地址和机器码，右边是指令，非常适合对照学习。

## 4. Stage 1 代码导读

当前磁盘镜像布局：

```
LBA 0 / CHS 第 1 扇区   boot.asm（512 字节）   -> BIOS 读到 0x7C00
LBA 1 / CHS 第 2 扇区   stage2.asm（512 字节） -> boot.asm 读到 0x7E00
其余                    补零
```

### boot.asm：把 Stage 2 读进来

1. 关中断，设置 `DS/ES/SS=0`、`SP=0x7C00`；尽早保存 BIOS 传来的 `DL`（启动盘号），设置 `DF=0`（`cld`）后再开中断。
2. 用 `INT 10h` 设置 80×25 文本模式并清屏。
3. 用 CHS 方式调用 `INT 13h`：
   - `AH=02h` 读扇区，`AL=1` 个扇区
   - `CH=0`（柱面）、`CL=2`（CHS 扇区号从 1 开始，即 LBA 1）、`DH=0`（磁头）
   - `DL=启动盘号`，`ES:BX=0x0000:0x7E00`
4. 如果 `CF=1`，说明读盘失败：打印错误信息并停机；成功则远跳转到 `0x0000:0x7E00`。

Stage 2 目前正好占 1 个扇区（512 字节）。以后代码变长时，要同时修改 boot.asm 的 `STAGE2_SECTORS` 和 stage2.asm 末尾的填充，让 boot 扇区一次读够。

### stage2.asm：进入 32 位保护模式

1. 开头 `cli` 后不再开中断；此时 IDT 还没建立，不能使用 BIOS 中断。
2. 通过端口 `0x92` 打开 A20 地址线，允许访问 1MB 以上的内存。
3. `lgdt` 加载最小的 GDT：空描述符 + 一个 4GB 平坦代码段（选择子 `0x08`）+ 一个 4GB 平坦数据段（选择子 `0x10`）。
4. 设置 `CR0.PE=1`，然后远跳转到 `0x08:...`：把 `CS` 换成代码段选择子，并切换到 32 位指令。
5. 把所有数据段寄存器设为 `0x10`、设置 `ESP` 后，直接用 `lodsb` 把字符串写进 `0xB8000`：每个字符 2 字节，低字节是字符，高字节是属性 `0x07`。
6. `cli; hlt` 停机。保护模式下 CPU 已不再使用 BIOS，所以这里没有 `int 0x10`。

## 5. 学习路线图

每个阶段都建议单独 git 提交一次，并写下“验收标准”。**不要一次做完所有阶段**，每阶段跑通再继续。

| 阶段 | 你会学到 | 完成后的验收 |
|---|---|---|
| **0. 启动扇区** ✅ | BIOS 启动流程、实模式、`int 0x10`、链接/镜像的基本概念 | QEMU 中打印 `Hello, OS!` |
| **1. 两阶段引导 + 保护模式** ✅ | `int 0x13` 读磁盘、加载第二个扇区、A20 地址线、GDT、`CR0.PE`、远跳转、直接写 VGA 显存 | Stage 2 运行并进入 32 位保护模式，输出 `Hello from 32-bit protected mode!` |
| **2. C 语言内核 + VGA** | freestanding C、链接脚本、VGA 文本显存 `0xB8000`、自己写 `memset/memcpy` | C 内核清屏并用 `vga_putchar` 打印 |
| **3. 中断与输入** | IDT、异常、PIC 重映射、PIT 时钟、IRQ、键盘扫描码、端口 I/O | 屏幕计时滴答；按键能回显 |
| **4. 内存管理** | 链接脚本符号、物理页分配（位图）、分页（页目录/页表）、`kmalloc` | 开启分页后内核仍正常运行，分配器测试通过 |
| **5. 进程与调度** | TSS、上下文切换、ring 3、系统调用入口、简单的调度器、ELF 加载 | 两个任务轮流打印；运行一个简单的用户态程序 |
| **6. 文件系统与 shell** | 内存文件系统或 FAT、文件描述符、系统调用分发 | shell 能执行 `ls` / `cat` / `echo` |
| **可选** | 图形模式、网络（RTL8139）、SMP、真正的磁盘驱动 | 量力而行 |

**下一步（Stage 2）**：用 `i686-linux-gnu-gcc` 编译一个最小 C 内核，由引导代码（在进入保护模式之前用 `INT 13h`）把它加载到内存，然后跳进 C 的 `kernel_main()`。目标先做到在 C 里清屏并打印；此时仍然不要开中断，也不涉及分页。

### 工具链说明

从 Stage 2 开始，C 内核使用 `i686-linux-gnu-gcc` 这类 32 位交叉编译器编译，例如：

```bash
i686-linux-gnu-gcc -ffreestanding -fno-pic -fno-stack-protector -m32 -c kernel.c -o kernel.o
ld -m elf_i386 -T linker.ld -o build/kernel.elf build/kernel.o
```

几点说明：

- `gcc-i686-linux-gnu` 与 `gcc-multilib` 冲突，不要同时安装；这里选用前者作为 32 位交叉编译器。
- OSDev 圈子里常见的“真·交叉编译器”是 `i686-elf-gcc`（需要自己从源码构建）。apt 提供的 `i686-linux-gnu-gcc` 目标是 Linux，但配合 `-ffreestanding`、`-nostdlib` 和 `ld -m elf_i386`，做我们的内核已经足够；以后遇到问题时再换 `i686-elf` 也不迟。
- 需要重新安装工具链时，在 Ubuntu 里运行 `bash scripts/setup-ubuntu.sh`。
- 也可以直接在 Windows 用 PowerShell 构建启动扇区（见上文）；但 C 内核阶段建议在 Linux / WSL 里用 `make` 开发。

## 6. 学习资源

- **OSDev Wiki**（最重要的百科）：<https://wiki.osdev.org/>  
  入门必读：<https://wiki.osdev.org/Bare_Bones>、<https://wiki.osdev.org/Rolling_Your_Own_Bootloader>、<https://wiki.osdev.org/Boot_Sequence>
- **Nick Blundell, _Writing a Simple Operating System — from Scratch_**（和本路线最接近的免费 PDF）：<https://www.cs.bham.ac.uk/~exr/lectures/opsys/10_11/lectures/os-dev.pdf>
- **_The Little OS Book_**（保护模式 + 简单文件系统）：<https://littleosbook.github.io/>
- **xv6（MIT）**（读完前几阶段后看它，学会真正的内核结构）：<https://github.com/mit-pdos/xv6-riscv> 和 <https://pdos.csail.mit.edu/6.828/2023/xv6.html>；想读 x86 引导代码可看 <https://github.com/mit-pdos/xv6-public> 的 `bootasm.S` / `bootmain.c`。
- **Intel 软件开发者手册**（查指令、保护模式、分页的权威资料）：<https://www.intel.com/content/www/us/en/developer/articles/technical/intel-sdm.html>
- QEMU 文档：<https://www.qemu.org/docs/master/>

## 7. 容易踩的坑

- 启动扇区必须恰好 **512 字节**，最后两字节必须是 `0x55 0xAA`；Stage 2 目前也必须是 512 字节（`build.ps1` 和 `make` 都会检查）。
- boot.asm 的 `[ORG 0x7C00]` 和 stage2.asm 的 `[ORG 0x7E00]` 都不能漏，否则字符串和跳转地址全错。
- 实模式下记得先把 `DS/ES/SS` 清零；`SS` 和 `SP` 赋值前先关中断。
- 进入保护模式后不能再调用 BIOS 的 `int 10h` / `int 13h`；要用远跳转刷新 `CS`；IDT 建好前保持关中断。
- Stage 2 变长时，同时调整 `STAGE2_SECTORS`、读取扇区数和末尾填充，并确认它没有超过加载范围。
- `int 0x10` 的字符 13 是回车（回到行首）、10 是换行；只发 10 不会回到行首。
- BIOS 中断和实模式只是“跳板”。Stage 1 已进入保护模式；从 Stage 2 开始要自己接管更多硬件，最终连中断控制器、IDT 都要自己建立。
- 目标要小：先做到“能启动、能打印、能响应键盘”，再谈文件系统和图形界面。
- QEMU 里卡住时，可以加 `-d int,cpu_reset -D qemu.log` 让 QEMU 记录中断和 CPU 复位，方便定位问题。
