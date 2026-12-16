# ox-core-rv32i

> 獨立以 SystemVerilog 開發之 5 級管線 32-bit RISC-V（RV32I）Bare-Metal 處理器核心，具備集中式管線凍結控制與 AMBA 3 AHB-Lite 相容資料記憶體介面。
>
> *A 5-stage pipelined RV32I bare-metal processor core written in SystemVerilog, verified with EEMBC CoreMark on Verilator and architected for AMBA 3 AHB-Lite integration.*

---

## 1. 專案總覽與核心規格

本專案從 RISC-V ISA 規格書出發，依可合成 RTL 設計規範與開源 EDA 工具鏈建構處理器核心，目標驗證流程涵蓋 `Spec -> RTL -> Simulation -> Synthesis -> FPGA Prototyping`。

| 項目 | 規格與現況 |
|---|---|
| **指令集架構（ISA）** | RV32I（Bare-Metal，目前不含 M/C/Zicsr 擴充） |
| **微架構（Microarchitecture）** | 5 級管線（IF / ID / EX / MEM / WB），含資料前推與集中式危障控制 |
| **記憶體介面拓撲** | `[待補：例如 Harvard 獨立指令／資料介面，32-bit 位址與資料寬度]` |
| **分支處理機制** | `[待補：例如 EX 級解析分支、Static Predict-Not-Taken、Taken Penalty = 2 Cycles]` |
| **硬體描述語言** | SystemVerilog |
| **匯流排介面狀態** | 原生資料記憶體介面已完成 AMBA 3 AHB-Lite 相容重構；2-State Master BIU 開發中 |
| **開發與模擬環境** | Ubuntu 24.04 LTS / Verilator `[待補版本]` / `riscv64-unknown-elf-gcc` `[待補版本]` / GTKWave |
| **驗證狀態** | 通過 Bare-Metal C Smoke Test 與 EEMBC CoreMark 全部 4 組 Golden CRC（0-Wait-State） |

---

## 2. 微架構設計重點

> `[待補：於 doc/ 放入微架構方塊圖後，改為 ![Microarchitecture](doc/arch_block_diagram.png)]`

### 2.1 五級管線與資料前推
* 獨立實作取指（IF）、譯碼（ID）、執行（EX）、訪存（MEM）、寫回（WB）五級管線與完整資料路徑（Datapath）。
* 實作 EX/MEM 與 MEM/WB 資料前推（Forwarding）路徑，以及 Load-Use Hazard 偵測與氣泡插入機制。

### 2.2 集中式管線凍結與寫回防呆（HFU / WB）
* 將危障與前推單元（HFU）及 WB 級升級為單一 `global_stall` 全管線凍結機制，防止匯流排背壓（Backpressure）期間發生跨級狀態錯位。
* 確立嚴格控制優先權：`dm_stall > branch_flush > load_use_stall`。
* 於 WB 級實作 `rf_commit_wen` 閘控邏輯，確保管線凍結期間不會對 Register File 產生重複寫回（Duplicate Write-Back）。

### 2.3 AMBA 3 AHB-Lite 相容資料記憶體介面（LSU / MEM）
* 重構核心原生資料記憶體介面以對接標準匯流排：LSU 改輸出 `dm_size[2:0]`（直接對映 AHB-Lite `HSIZE` 編碼），並保留 Store Aligner 位元組複製填充（Byte Replication）機制。
* 於 MEM 級建立非對齊存取（Misalign）偵測與副作用遮蔽邏輯（`dm_misalign`、`dm_req`、`dm_wen`、`rf_wen_o`）。
* *現行規格邊界*：因 Phase 1 尚未導入 CSR 與異常處理（Trap），非對齊存取目前採硬體靜默遮蔽保護（阻斷匯流排寫入與暫存器更新），後續將於 Phase 2 銜接正式 Exception 機制。

---

## 3. 驗證結果與效能基準（EEMBC CoreMark）

於理想 0-Wait-State 記憶體模型下，使用 `riscv64-unknown-elf-gcc` 交叉編譯並以 Verilator 執行驗證：

| 測試項目 | 模擬與編譯條件 | 驗證結果 | 效能基準 |
|---|---|---|---|
| **Bare-Metal C Smoke Test** | Verilator (0-Wait-State) | **PASS** | `[待補：涵蓋指令或功能項目]` |
| **EEMBC CoreMark** | `-march=rv32i -mabi=ilp32` `[待補：-O2/-O3 與 Iterations]` | **PASS（4/4 Golden CRCs）** | CPI: `[待補]` / CoreMark/MHz: `[待補]` |

```text
[待補：貼上 CoreMark 實際終端機輸出 Log，須包含 4 組 CRC 校驗值、Total ticks / Cycles 與 Correct operation validated]
```

---

## 4. 目錄結構與設計文件

```text
ox-core-rv32i/
├── doc/        # 規格書、RTL 架構方塊圖、關鍵波形與設計筆記
├── rtl/        # [待補：依實際資料夾名稱與子模組修改]
├── tb/         # [待補：Verilator / SystemVerilog Testbench]
├── sw/         # [待補：Bare-Metal C Smoke Test、CoreMark 與 Linker Script]
└── Makefile    # [待補：編譯與模擬自動化腳本]
```

詳細微架構規格、介面訊號定義與除錯紀錄請參閱 [`doc/`](./doc/) 目錄。

---

## 5. 快速開始（Quick Start）

### 環境需求（Ubuntu 24.04 LTS）
* Verilator `[待補：版本號]`
* RISC-V GNU Toolchain（`riscv64-unknown-elf-gcc` `[待補：版本號]`）
* GTKWave（選用，檢視模擬波形）

### 編譯與執行模擬

```bash
git clone [https://github.com/ReidJunhaoXie/ox-core-rv32i.git](https://github.com/ReidJunhaoXie/ox-core-rv32i.git)
cd ox-core-rv32i

# 執行 Bare-Metal Smoke Test
[待補：例如 make run_smoke]

# 執行 EEMBC CoreMark 驗證
[待補：例如 make run_coremark]

# 開啟波形檢視（選用）
[待補：例如 gtkwave build/wave.vcd]
```

---

## 6. 開發路線圖（Roadmap）

### Phase 1：Bare-Metal 5 級管線核心（已完成）
- [x] RV32I 五級管線（IF / ID / EX / MEM / WB）、資料前推與危障控制
- [x] Bare-Metal C Smoke Test 與 EEMBC CoreMark 全部 4 組 Golden CRC 驗證（0-Wait-State 基準）
- [x] 原生資料記憶體介面重構（`dm_size[2:0]`、Store Aligner、MEM 級 MisAlign 副作用遮蔽）
- [x] `global_stall` 集中式管線凍結與 `rf_commit_wen` 防重複寫回機制

### Phase 2：AMBA 匯流排整合、系統化與 FPGA 原型驗證（進行中）
- [ ] 2-State AMBA 3 AHB-Lite Master BIU 實作與隨機背壓（Backpressure）壓力測試
- [ ] `ox-soc` 子系統整合（ROM / RAM / Timer / UART / GPIO / SPI 等標準周邊）
- [ ] CPI 瓶頸剖析與微架構優化（如 Store Buffer）
- [ ] CSR、CLINT 與 Exception / Interrupt 異常處理機制，目標啟動 RTOS
- [ ] Intel MAX 10（Terasic DE10-Lite）Quartus Prime 合成、STA 時序分析與上板驗證

### Phase 3：客製化指令集擴充（長期探索）
- [ ] 探索針對邊緣運算負載之 RISC-V 客製化矩陣運算指令（Custom ISA / Matrix Accelerator）

---

## 7. 授權條款（License）

本專案採用 `[待補：MIT / Apache-2.0]` 授權條款，詳見 [`LICENSE`](./LICENSE)。
