`timescale 1ns/1ps

module tb_coremark;

    logic        clk;
    logic        rst_n;

    // IMEM 介面
    logic [31:0] imem_addr;
    logic [31:0] imem_rdata;

    // DMEM 介面
    logic        dmem_req;
    logic        dmem_stall;
    logic        dmem_we;           // 對齊的 store
    logic [31:0] dmem_addr;         // 完整的 byte 位址
    logic [2:0]  dmem_size;         // hsize
    logic        dmem_misalign;     // 不對齊的存取（core 不送出、也不寫回）
    logic [31:0] dmem_wdata;
    logic [31:0] dmem_rdata;

    // 時脈產生（100 MHz 僅為模擬時間單位，不影響 Cycle 數換算）
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // 實例化核心（左邊是 ox_core 的埠口名稱）
    ox_core u_dut (
        .clk          (clk),
        .reset_n      (rst_n),
        .pc_im        (imem_addr),
        .instr_im     (imem_rdata),
        .biu_stall    (dmem_stall),           // DM issue
        .core_req     (dmem_req),               // core issue
        .dm_addr      (dmem_addr),
        .dm_wen       (),               // 不對齊的 store 也是 1，所以改用 dm_wen_o
        .dm_wen_o     (dmem_we),
        .hsize        (dmem_size),
        .dm_misalign  (dmem_misalign),
        .dm_wdata     (dmem_wdata),
        .dm_rdata_raw (dmem_rdata)
    );

    dummy_iram u_iram (
        .imem_addr_i    (imem_addr),
        .imem_rdata_o   (imem_rdata),
        .clk            (clk)
    );

    dummy_dram u_dram (
        .clk            (clk),
        .rst_n          (rst_n),
        .dmem_req_i     (dmem_req),
        .dmem_we_i      (dmem_we),
        .dmem_addr_i    (dmem_addr),
        .dmem_size_i    (dmem_size),
        .dmem_wdata_i   (dmem_wdata),
        .dmem_rdata_o   (dmem_rdata),
        .dmem_stall_o   (dmem_stall)
    );

    // Reset 與逾時看門狗（防止卡死無窮迴圈）
    longint max_cycles;
    longint sim_cycles;

    initial begin
        if (!$value$plusargs("MAX_CYCLES=%d", max_cycles)) begin
            max_cycles = 50000000; // 預設上限 5000 萬拍
        end
        rst_n = 1'b0;
        repeat (5) @(posedge clk);
        #1 rst_n = 1'b1;           // 正緣過後 1 ns 才放開，避免和 core 的同步 reset 搶同一個正緣
    end

    // sim_cycles 在 reset 期間歸零（不在宣告時給初值，避免 Verilator 5.038 起的 PROCASSINIT 警告）
    always @(posedge clk) begin
        if (!rst_n)
            sim_cycles <= 0;
        else begin
            sim_cycles <= sim_cycles + 1;
            if (sim_cycles >= max_cycles)
                $fatal(1, "[TIMEOUT] Simulation exceeded %0d cycles! Last PC=0x%08x",
                       max_cycles, imem_addr);
        end
    end

    // 取指位址必須在 IMEM 內且對齊，否則是跳轉位址算錯（link.ld 保留 IMEM 最後 8 bytes 給推測取指）
    always @(posedge clk) begin
        if (rst_n && (imem_addr[31:16] != 16'h0000 || imem_addr[1:0] != 2'b00))
            $fatal(1, "[ERROR] Instruction fetch outside IMEM or misaligned: PC=0x%08x", imem_addr);
    end

    // 不對齊的存取會被 core 默默丟掉，結果會錯，所以直接停下（PC 是那道 load/store 的位址）
    always @(posedge clk) begin
        if (rst_n && dmem_misalign)
            $fatal(1, "[ERROR] Misaligned access: addr 0x%08x hsize %b at PC=0x%08x",
                   dmem_addr, dmem_size, u_dut.pc_add4_ex_mem - 32'd4);
    end

endmodule
