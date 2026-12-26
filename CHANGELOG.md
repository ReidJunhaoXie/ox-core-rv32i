# Changelog

## v0.2.0-sync-ram (2026-12-26)
- `ifu` / `core`: 新增早 `pc` 一拍的 `pc_im` (comb-logic: 含 `pc_en` 維持與 `reset_n` 控制) drive IMEM，讓 sync-read 的指令與 `pc` 對齊
- `dummy_iram`: 改為 1-cycle synchronous read
- `dummy_dram`: read 路徑改為 1-cycle synchronous read；Load 第 1 拍拉 `dm_stall` (Load 2 cycles，Store 維持 1 cycle)
- `lsu`: 未更動，沿用既有 `dm_stall` / `global_stall` 路徑
- `sw/Makefile`: `run_coremark` 補上 `[0]crcfinal` 檢查，將 `CoreMark/MHz` 結果寫入 `sim.log`
- CoreMark (`ITERATIONS=10`): 4/4 CRC PASS，`11,244,485` ticks (`0.889 CoreMark/MHz`，較 `v0.1.0` 增加 `548,225` cycles)

## v0.1.0-comb-ram (2026-12-19)
- RV32I 5-stage in-order core (`IF/ID/EX/MEM/WB`)，具備 EX/MEM 與 MEM/WB forwarding、load-use stall、predict-not-taken branch (2-cycle penalty)
- Harvard 架構，驗證環境採 64KB combinational-read IMEM / 64KB combinational-read DMEM 與模擬用 MMIO (`CYCLE_LO/HI`、`SIM_CHAR`、`SIM_EXIT`)
- Native bus interface (`dm_req`、`dm_wen`、`dm_size[2:0]`、`addr[31:0]`、`dm_stall`、`global_stall`)，misaligned access 直接遮蔽 bus request 與 RF write enable
- Bare-metal C Smoke Test PASS (`934` cycles)
- CoreMark v1.02 (`96a71e4`, `ITERATIONS=10`): 4/4 CRC PASS，`10,696,260` ticks (`0.935 CoreMark/MHz`)