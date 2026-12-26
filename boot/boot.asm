; ============================================================================
;  myOS - Stage 1：第一阶段引导加载器（boot sector）
;
;  BIOS 把本扇区加载到 0x7C00 并跳转过来。这里的任务：
;    1. 保存 BIOS 传来的启动盘号 DL；
;    2. 用 BIOS INT 13h 把 Stage 2 从磁盘读到 0x7E00；
;    3. 跳转到 Stage 2。
;
;  磁盘布局（LBA 从 0 开始，CHS 扇区号从 1 开始）：
;    LBA 0 / CHS 第 1 扇区   本启动扇区（512 字节）
;    LBA 1 / CHS 第 2 扇区   Stage 2（512 字节）
; ============================================================================

[BITS 16]
[ORG 0x7C00]

STAGE2_SECTORS   equ 1
STAGE2_LOAD_ADDR equ 0x7E00

start:
    cli
    xor ax, ax
    mov ds, ax
    mov [boot_drive], dl      ; 尽早保存启动盘号，后面的 BIOS 调用可能改写 DL
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00            ; 栈向下生长，位于启动扇区下方
    cld                       ; DF=0：lodsb 向高地址方向
    sti                       ; 恢复中断，后面还要调用 BIOS 磁盘/视频服务

    ; 设置 80x25 文本模式并清屏
    mov ax, 0x0003
    int 0x10

    ; 用 CHS 方式读取 Stage 2：
    ;   AH=02h 读扇区；AL=扇区数；CH=柱面；CL=起始扇区号（从 1 开始）；
    ;   DH=磁头；DL=驱动器；ES:BX=读入地址
    mov ah, 0x02
    mov al, STAGE2_SECTORS
    mov ch, 0                 ; 柱面 0
    mov cl, 2                 ; CHS 第 2 扇区（= LBA 1）
    mov dh, 0                 ; 磁头 0
    mov dl, [boot_drive]
    mov bx, STAGE2_LOAD_ADDR  ; ES=0，所以读入物理地址 0x7E00
    int 0x13
    jc disk_error             ; CF=1 表示读盘失败

    jmp 0x0000:STAGE2_LOAD_ADDR   ; 远跳转：CS=0，IP=0x7E00

disk_error:
    mov si, err_msg
    call print_string
    cli
.halt:
    hlt
    jmp .halt

; 以 0 结尾的字符串，通过 BIOS TTY 输出，DS:SI 指向字符串
print_string:
    mov ah, 0x0E
    xor bx, bx                ; BH=0：第 0 页
.next_char:
    lodsb
    test al, al
    jz .done
    int 0x10
    jmp .next_char
.done:
    ret

boot_drive: db 0
err_msg:    db 'Disk read error', 13, 10, 0

times 510 - ($ - $$) db 0
dw 0xAA55
