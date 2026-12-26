# myOS Makefile —— 在 WSL / Linux 中使用
#
#   make               构建 build/os.img
#   make run           用 QEMU 启动（WSLg 下会弹出窗口）
#   make run-curses    窗口不可用时，用终端 curses 界面启动
#   make toolchain-check  检查交叉编译器、NASM、QEMU 是否就绪
#   make clean         删除 build/

NASM ?= nasm
QEMU ?= qemu-system-i386
CROSS_COMPILE ?= i686-linux-gnu-

BUILD  := build
BOOT   := $(BUILD)/boot.bin
STAGE2 := $(BUILD)/stage2.bin
IMG    := $(BUILD)/os.img

QEMUFLAGS := -m 32 -drive file=$(IMG),format=raw,if=floppy -boot a -no-reboot

.PHONY: all run run-curses toolchain-check clean

all: $(IMG)

toolchain-check:
	@echo "== 工具链检查 =="
	@$(CROSS_COMPILE)gcc --version | head -n 1
	@ld --version | head -n 1
	@$(NASM) -v
	@$(QEMU) --version | head -n 1
	@gdb --version | head -n 1

$(BUILD):
	mkdir -p $(BUILD)

$(BOOT): boot/boot.asm | $(BUILD)
	$(NASM) -f bin $< -o $@ -l $(BUILD)/boot.lst

$(STAGE2): boot/stage2.asm | $(BUILD)
	$(NASM) -f bin $< -o $@ -l $(BUILD)/stage2.lst

$(IMG): $(BOOT) $(STAGE2)
	@test "$$(stat -c%s $(BOOT))" -eq 512 || { echo "错误：启动扇区必须是 512 字节"; exit 1; }
	@test "$$(tail -c 2 $(BOOT) | od -An -tx1 | tr -d ' \n')" = "55aa" || { echo "错误：缺少 0x55AA 启动签名"; exit 1; }
	@test "$$(stat -c%s $(STAGE2))" -eq 512 || { echo "错误：Stage 2 必须是 512 字节"; exit 1; }
	cat $(BOOT) $(STAGE2) > $@
	truncate -s 1474560 $@
	@echo "构建完成：$@"

run: $(IMG)
	$(QEMU) $(QEMUFLAGS)

run-curses: $(IMG)
	$(QEMU) $(QEMUFLAGS) -display curses

clean:
	rm -rf $(BUILD)
