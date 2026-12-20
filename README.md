# ox-core-rv32i
ox-core-rv32i 實作一個單核 32-bit 的 RV32I bare-metal core，全程採用 SystemVerilog。專案的目標是一步一步的從最基礎的 single cycle 一路推演到使用商用 bus 的 SoC: 先建立理想記憶體的 baseline，接著導入同步記憶體與 AHB-Lite BIU (在另一專案正在進行 AHB-Lite BIU 整合驗證)。
目前已經通過 CoreMark 驗證，正在進行 CPI 瓶頸分析。後續會做 synthesis 與 STA，搭配 CPI 分析結果，在不降低 Fmax 的前提下，透過修改微架構降低 CPI。
目前版本為 combinational-read RAM (**v0.1.0-comb-ram**)。

## 1. 特色
1. **ISA**: 支援 RV32I ISA (目前無 M/C/Zicsr)
2. **Pipeline**: 5-stage pipeline (IF/ID/EX/MEM/WB)，具備 hazard detection 以及 data forwarding
3. **Memory**: Harvard architecture，IMEM/DMEM 介面分離
4. **Bus**: Core 對外用 native interface，可透過 BIU 轉接 AHB-Lite / AXI4-Lite (正在實作 AHB-Lite BIU)
5. **Verification**: 通過 EEMBC CoreMark 驗證

## 2. 硬體架構
- **Block Diagram**
![block diagram](doc/pic/block_diagram.png)
- **Branch/Forwarding**: Branch 機制是 predict-not-taken，penalty 是 2-cycle，支援 EX/MEM 以及 MEM/WB forwarding、load-use stall
- **DMEM Interface**: Core 不綁定特定 bus interface，輸出 `dm_req`、`dm_wen`、`dm_size[2:0]` 等 native interface 訊號，可透過 BIU 轉 AHB-Lite，目前驗證環境使用 combinational-read memory
- **IMEM Interface**: IMEM 直接連到 Core，不透過 Bus，目前驗證環境使用 combinational-read memory
- **Backpressure**: 整個 pipeline 共用 `global_stall`
- **Misaligned Access**: 尚未實作 Exception / Trap，目前資料存取採保護機制，misaligned access 會直接阻擋 bus request 以及 Register File Write Enable

> 詳細架構見 HackMD [https://hackmd.io/@junhao11011012/top_level](https://hackmd.io/@junhao11011012/top_level)

## 3. 記憶體空間規劃
- 64KB combinational-read IMEM、64KB combinational-read DMEM 與 MMIO
- MMIO
    - `CYCLE_LO` / `CYCLE_HI` 提供 64-bit cycle counter 給 CoreMark 計時
    - `SIM_CHAR` / `SIM_EXIT` 純模擬用，供 testbench 輸出字元跟結束模擬

| 範圍 | 用途 | 權限 | 說明 |
| --- | --- | --- | --- |
| `0x0000_0000`-`0x0000_FFFF` | IMEM (64KB) | RO | `.text` |
| `0x1000_0000`-`0x1000_FFFF` | DMEM (64KB) | RW | `.rodata` / `.data` / `.bss`、Stack |
| `0x4000_0000`-`0x4000_0003` | MMIO `CYCLE_LO` | RO | 64-bit cycle counter `[31:0]` |
| `0x4000_0004`-`0x4000_0007` | MMIO `CYCLE_HI` | RO | 64-bit cycle counter `[63:32]` |
| `0x4000_0008`-`0x4000_000B` | MMIO `SIM_CHAR` | WO | 寫入輸出 ASCII 字元 (`wdata[7:0]`)  |
| `0x4000_000C`-`0x4000_000F` | MMIO `SIM_EXIT` | WO | 寫入 exit code 觸發 `$finish` |

![memory space](doc/pic/mem_map.png)

## 4. 檔案架構
- `doc/` : spec、block diagram、CoreMark Report
- `rtl/` : RTL design
- `tb/` : testbench
- `sw/` : Makefile、測試程式
    - `port/`: link.ld、start.S
    - `smoke/`: smoke test
    - `coremark_src/`: CoreMark source code
    - `coremark_port/`: 從 `barebones` 修改的 porting layer

## 5. 驗證與 CoreMark 結果
- **驗證環境**:
    - Memory: Ideal IMEM/DMEM (`dm_stall=0`)，請見章節 `3. 記憶體空間規劃`
    - Tool: 
        - CoreMark v1.02 (`96a71e4`)
        - Ubuntu 24.04
        - Verilator 5.049-devel
        - riscv64-unknown-elf-gcc (GCC 13.2.0)
- **驗證結果**:
    - Smoke Test: PASS
        - stack init、address mapping、byte load
        - mul/div (`libgcc`)、function call、branch
        - MMIO
    - CoreMark: PASS (4/4 CRC)
        - Version: commit `96a71e4`
        - Performance: 0.935 CoreMark/MHz (`ITERATIONS=10`、`Total ticks=10696260`、`TICKS_PER_SEC=1M`，計算方式為 `ITERATIONS / (Total Ticks / 10^6)`，屬於 ideal memory 下的模擬效能，非 EEMBC 官方效能)
- **Smoke Report**:
```text
Smoke Test: prod=0x0000DB18 quot=0x000010DA cycles=0x00000127
[SIM] Program exited with code 0 at cycle 934
```
- **CoreMark Report**:
```text
2K performance run parameters for coremark.
CoreMark Size    : 666
Total ticks      : 10696260
Total time (secs): 10
Iterations/Sec   : 1
Iterations       : 10
Compiler version : GCC13.2.0
Compiler flags   : -march=rv32i -mabi=ilp32 -O2 -ffreestanding -nostdlib -Wall
Memory location  : STATIC
seedcrc          : 0xe9f5
[0]crclist       : 0xe714
[0]crcmatrix     : 0x1fd7
[0]crcstate      : 0x8e3a
[0]crcfinal      : 0xfcaf
Correct operation validated. See README.md for run and reporting rules.

[SIM] Program exited with code 0 at cycle 10741775
```
## 6. 開發規劃與進度
- `[Done]` RV32I 5-stage core (forwarding、load-use stall)
- `[Done]` Bare-metal C smoke test 與 CoreMark 4/4 CRC (comb IMEM/DMEM)
- `[Done]` 調整 native bus interface 以相容 AHB-Lite (LSU 介面、Hazard / Forwarding Unit `global_stall` 與 WB Write Masking)
- `[WIP]` Synchronous-read IMEM / DMEM 與 random stall backpressure 測試
- `[WIP]` 2-state AHB-Lite Master BIU
- `[WIP]` CPI 分析與純核心 Synthesis / STA(Core + BIU + 同步 SRAM，改善 Fmax 並建立 Slack Map)
- `[Todo]` 微架構改進 (前提是不壓低 Fmax，優先用高 Slack 的 pipeline stage 改善 CPI)
- `[Todo]` `ox-soc` 整合 (ROM / RAM / Timer / UART / GPIO / SPI)
- `[Todo]` Custom ISA (矩陣或者乘法運算指令)
- `[Todo]` CSR / CLINT / Exception & Interrupt (目標跑 RTOS)
- `[Todo]` Intel MAX 10 DE10-Lite SoC Quartus synthesis、STA 與上板實測

## 7. 執行流程
- 安裝 Verilator 5.0 以上、`gcc-riscv64-unknown-elf`、`bsdextrautils`
- `git clone --recursive https://github.com/ReidJunhaoXie/ox-core-rv32i.git`
- `cd ox-core-rv32i`
- `make -C sw run_smoke` 
- `make -C sw run_coremark` 
 
## 8. License
- 專案程式碼 (RTL、TB、Porting Layer) 採用 Apache-2.0 License
- `coremark_src/` 依照 CoreMark 原有授權條款

