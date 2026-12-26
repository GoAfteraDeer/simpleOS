; ============================================================================
;  myOS - Stage 1：第二阶段引导代码
;
;  boot.asm 把本扇区从磁盘读到 0x7E00 并跳转到这里。
;  本阶段做三件事：
;    1. 打开 A20 地址线，允许访问 1MB 以上的内存；
;    2. 建立最简单的平坦 GDT，把 CPU 切换到 32 位保护模式；
;    3. 用 32 位代码直接向 VGA 文本显存 0xB8000 写字符串。
;
;  注意：进入保护模式后不能再调用 BIOS 中断；这里也没有建立 IDT，
;        所以整个阶段保持关中断。IDT 和中断处理会在后续阶段实现。
; ============================================================================

[BITS 16]
[ORG 0x7E00]

CODE_SEG equ 0x08
DATA_SEG equ 0x10

stage2_entry:
    cli
    xor ax, ax
    mov ds, ax                ; 不依赖 boot.asm 留下的段寄存器状态
    mov es, ax

    ; Fast A20 gate：端口 0x92 的 bit 1 置 1
    in al, 0x92
    or al, 2
    and al, 0xFE              ; bit 0 是 fast reset，保持为 0
    out 0x92, al

    lgdt [gdt_descriptor]

    ; CR0.PE = 1，进入保护模式
    mov eax, cr0
    or eax, 1
    mov cr0, eax

    ; 远跳转：把 CS 换成 0x08，刷新流水线，切到 32 位代码
    jmp CODE_SEG:protected_mode_entry

[BITS 32]
protected_mode_entry:
    mov ax, DATA_SEG
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov esp, 0x7C00           ; 栈顶仍用 0x7C00，向下生长，不会覆盖 0x7E00 的代码
    cld

    ; 直接写 VGA 文本显存：每个字符占 2 字节（字符 + 属性）
    mov esi, msg
    mov edi, 0xB8000
    mov ah, 0x07
.loop:
    lodsb
    test al, al
    jz .done
    mov [edi], al
    mov [edi + 1], ah
    add edi, 2
    jmp .loop
.done:
    cli
.hang:
    hlt
    jmp .hang

msg db 'Hello from 32-bit protected mode!', 0

align 8
gdt_start:
    dq 0                      ; 第 0 项必须是空描述符
gdt_code:
    dw 0xFFFF
    dw 0x0000
    db 0x00
    db 0x9A                   ; P=1, DPL=0, 代码段，可读可执行
    db 0xCF                   ; G=1, D=1，段限长高 4 位 = 0xF
    db 0x00
gdt_data:
    dw 0xFFFF
    dw 0x0000
    db 0x00
    db 0x92                   ; P=1, DPL=0, 数据段，可读可写
    db 0xCF
    db 0x00
gdt_end:

gdt_descriptor:
    dw gdt_end - gdt_start - 1
    dd gdt_start

times 512 - ($ - $$) db 0
