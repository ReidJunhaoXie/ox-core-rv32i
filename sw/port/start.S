.section .text.init
.global _start

_start:
    /* 1. 初始化 Global Pointer（必須關閉 relaxation，防止展開成 addi gp, gp, 0） */
    .option push
    .option norelax
    la   gp, __global_pointer$
    .option pop

    /* 2. 初始化 Stack Pointer */
    la   sp, _stack_top

    /* 3. 清零 .bss 區段 */
    la   t0, __bss_start
    la   t1, __bss_end
1:
    bgeu t0, t1, 2f
    sw   zero, 0(t0)
    addi t0, t0, 4
    j    1b

2:
    /* 4. 呼叫 C 語言 main() */
    call main

    /* 5. main() 返回後將回傳值 a0 寫入 MMIO SIM_EXIT 結束模擬 */
    li   t0, 0x4000000C
    sw   a0, 0(t0)

3:
    j    3b
