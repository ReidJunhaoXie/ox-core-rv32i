OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
    IMEM (rx)  : ORIGIN = 0x00000000, LENGTH = 64K - 8   /* 最後 8 bytes 留給推測取指 */
    DMEM (rwx) : ORIGIN = 0x10000000, LENGTH = 64K
}

SECTIONS
{
    /* 指令區：全部進 IMEM */
    .text : {
        *(.text.init)           /* _start 一定要排第一個（位址 0） */
        *(.text .text.*)
        . = ALIGN(4);
    } > IMEM

    /* 唯讀常數與字串：必須進 DMEM（哈佛架構下 LSU 僅存取 DMEM） */
    .rodata : {
        *(.rodata .rodata.*)
        *(.srodata .srodata.*)
        . = ALIGN(4);
    } > DMEM

    /* 已初始化全域變數 */
    .data : {
        __data_start = .;
        *(.data .data.*)
        *(.sdata .sdata.*)
        . = ALIGN(4);
        __data_end = .;
    } > DMEM

    /* Global Pointer 基準點（供 GCC Linker Relaxation 使用） */
    PROVIDE(__global_pointer$ = __data_start + 0x800);

    /* 未初始化全域變數：不佔 .bin 體積，開機由 start.S 清零 */
    .bss (NOLOAD) : {
        __bss_start = .;
        *(.bss .bss.*)
        *(.sbss .sbss.*)
        *(COMMON)
        . = ALIGN(4);
        __bss_end = .;
    } > DMEM

    /* 堆疊頂端放在 DMEM 最尾端（向下成長，16-byte 對齊） */
    _stack_top = ORIGIN(DMEM) + LENGTH(DMEM);

    /* 靜態資料之後至少要留 4 KB 給 Stack，不夠就讓連結直接失敗 */
    ASSERT(_stack_top - __bss_end >= 4096, "DMEM: less than 4 KB left for the stack")
}
