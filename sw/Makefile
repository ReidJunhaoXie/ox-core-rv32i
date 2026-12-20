# ==============================================================================
# ox-core-rv32i：Smoke Test 與 CoreMark（在 sw/ 底下執行；指令行開頭必須是 Tab）
#   make run_smoke      Smoke Test
#   make run_coremark   CoreMark 跑 10 次，檢查結果並將 CoreMark/MHz 寫入 sim.log
# 每個目標底下就是依序執行的命令：make 先印出命令再執行，任何一行失敗就停下來
# ==============================================================================

# 編譯 RTL 模擬器：沒有 -Wno-fatal，Verilator 的任何警告都會讓編譯失敗
# 兩個 run 目標都會先跑這裡；RTL 和 testbench 都沒改時，Verilator 會直接跳過
build_sim:
	mkdir -p build
	verilator --binary --timing --timescale 1ns/1ps -O3 -j 0 --Mdir build/obj_dir \
		-F ../rtl/core/flist.f ../rtl/dummy_iram.sv ../rtl/dummy_dram.sv ../tb/tb_coremark.sv \
		--top-module tb_coremark

# 編譯 → 反組譯成 .dump（除錯時查 PC 用）→ 拆成 IMEM（.text）與 DMEM（.rodata、.data）→ 轉成 hex → 模擬
# hexdump 把每 4 bytes 印成一行 8 位 16 進位（-v：連續相同的 word 也要印，不能縮成 *）
run_smoke: build_sim
	mkdir -p build/smoke
	riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32 -O2 -ffreestanding -nostdlib -Wall \
		port/start.S smoke/main.c -T port/link.ld -lgcc -o build/smoke/smoke.elf
	riscv64-unknown-elf-objdump -d -M no-aliases build/smoke/smoke.elf > build/smoke/smoke.dump
	riscv64-unknown-elf-objcopy -O binary -j .text build/smoke/smoke.elf build/smoke/imem.bin
	riscv64-unknown-elf-objcopy -O binary -j .rodata -j .data build/smoke/smoke.elf build/smoke/dmem.bin
	hexdump -v -e '1/4 "%08x\n"' build/smoke/imem.bin > build/smoke/imem.hex
	hexdump -v -e '1/4 "%08x\n"' build/smoke/dmem.bin > build/smoke/dmem.hex
	build/obj_dir/Vtb_coremark +IMEM=build/smoke/imem.hex +DMEM=build/smoke/dmem.hex +MAX_CYCLES=500000

# 前半和 run_smoke 一樣。模擬輸出接了 tee（同時印在螢幕、存進 sim.log），模擬失敗時 make 不會
# 停在那一行，所以後面用 grep 逐行檢查 sim.log，找不到就停：模擬正常結束、seed + 4 組 CRC、CoreMark
# 自己的驗證（不滿 10 秒也不會印這行）。最後的 awk 在讀完檔案後（END）算 CoreMark/MHz，用 >> 附加
# 寫入 sim.log，再用 tail 印出那一行（fix: 不接管線，awk 的 exit 1 才會讓 make 停下來）；
# $$4 是 Total ticks 那行的第 4 欄。改跑的次數時三個地方要一起改：-DITERATIONS=10、awk 的 10、
# crcfinal 的 0xfcaf（跑 1 次時是 0xe714）
run_coremark: build_sim
	mkdir -p build/coremark
	riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32 -O2 -ffreestanding -nostdlib -Wall \
		-DPERFORMANCE_RUN=1 -DITERATIONS=10 -Icoremark_src -Icoremark_port \
		port/start.S coremark_src/core_*.c coremark_port/core_portme.c coremark_port/ee_printf.c \
		-T port/link.ld -lgcc -o build/coremark/coremark.elf
	riscv64-unknown-elf-objdump -d -M no-aliases build/coremark/coremark.elf > build/coremark/coremark.dump
	riscv64-unknown-elf-objcopy -O binary -j .text build/coremark/coremark.elf build/coremark/imem.bin
	riscv64-unknown-elf-objcopy -O binary -j .rodata -j .data build/coremark/coremark.elf build/coremark/dmem.bin
	hexdump -v -e '1/4 "%08x\n"' build/coremark/imem.bin > build/coremark/imem.hex
	hexdump -v -e '1/4 "%08x\n"' build/coremark/dmem.bin > build/coremark/dmem.hex
	build/obj_dir/Vtb_coremark +IMEM=build/coremark/imem.hex +DMEM=build/coremark/dmem.hex | tee build/coremark/sim.log
	grep -F '[SIM] Program exited with code 0' build/coremark/sim.log
	grep -F 'seedcrc          : 0xe9f5' build/coremark/sim.log
	grep -F '[0]crclist       : 0xe714' build/coremark/sim.log
	grep -F '[0]crcmatrix     : 0x1fd7' build/coremark/sim.log
	grep -F '[0]crcstate      : 0x8e3a' build/coremark/sim.log
	grep -F '[0]crcfinal      : 0xfcaf' build/coremark/sim.log
	grep -F 'Correct operation validated' build/coremark/sim.log
	awk '/Total ticks/ { t = $$4 } END { if (!t) exit 1; printf "[PASS] CoreMark/MHz = %.3f\n", 10 * 1000000 / t }' build/coremark/sim.log >> build/coremark/sim.log
	tail -n 1 build/coremark/sim.log

clean:
	rm -rf build
