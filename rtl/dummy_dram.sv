// 64 KB 資料記憶體（0x1000_0000）＋ MMIO（0x4000_0000）：CYCLE_LO/HI 唯讀、SIM_CHAR 印字、SIM_EXIT 結束
// 同步讀取：load 拆成兩拍，第一拍收下位址並發 stall，第二拍送出資料；store 照舊一拍寫入
module dummy_dram #(
    parameter int DEPTH_WORDS = 16384 // 64 KB = 16384 x 32-bit
) (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        dmem_req_i,    // 接 ox_core 的 core_req：對齊的 load 或 store
    input  logic        dmem_we_i,     // 接 ox_core 的 dm_wen_o：只有對齊的 store 才是 1
    input  logic [31:0] dmem_addr_i,   // 完整的 byte 位址
    input  logic [2:0]  dmem_size_i,   // ox_core 的 hsize：000 byte、001 halfword、010 word
    input  logic [31:0] dmem_wdata_i,
    output logic [31:0] dmem_rdata_o,
    output logic        dmem_stall_o   // 接 ox_core 的 stall 輸入：load 的第一拍為 1
);

    logic [31:0] mem [0:DEPTH_WORDS-1];
    logic [63:0] cycle_cnt;
    string       dmem_path;

    // 1. 自由運轉的 64-bit cycle 計數器
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) cycle_cnt <= 64'd0;
        else        cycle_cnt <= cycle_cnt + 64'd1;
    end

    // 2. 位址空間解碼（高 16 位元認 DMEM，高 24 位元認 MMIO）
    wire        is_dram  = (dmem_addr_i[31:16] == 16'h1000);
    wire        is_mmio  = (dmem_addr_i[31:8]  == 24'h4000_00);   // 只認 0x4000_0000 ~ 0x4000_00FF，避免 [15:8] 疊影
    wire [13:0] word_idx = dmem_addr_i[15:2];
    wire [7:0]  mmio_off = {dmem_addr_i[7:2], 2'b00};            // MMIO 也以 word 解碼

    // byte enable 由 size 與位址低 2 位元算出（和 AHB-Lite slave 一樣）
    logic [3:0] dmem_be;
    always_comb begin
        case (dmem_size_i)
            3'b000:  dmem_be = 4'b0001 << dmem_addr_i[1:0];          // sb
            3'b001:  dmem_be = 4'b0011 << {dmem_addr_i[1], 1'b0};    // sh
            default: dmem_be = 4'b1111;                              // sw
        endcase
    end

    // 3. 讀取：同步讀取，正緣收下位址，下一拍送出那個位址的整個 word（byte / halfword 由 core 自己挑）
    logic [31:0] raddr_q;
    always_ff @(posedge clk) raddr_q <= dmem_addr_i;

    always_comb begin
        dmem_rdata_o = 32'd0;
        if (raddr_q[31:16] == 16'h1000) begin
            dmem_rdata_o = mem[raddr_q[15:2]];
        end else if (raddr_q[31:8] == 24'h4000_00) begin
            case ({raddr_q[7:2], 2'b00})
                8'h00:   dmem_rdata_o = cycle_cnt[31:0];
                8'h04:   dmem_rdata_o = cycle_cnt[63:32];
                default: dmem_rdata_o = 32'd0;
            endcase
        end
    end

    // 4. load 拆成兩拍：第一拍 stall，位址在這拍結束時收進 raddr_q；第二拍放行，core 收下 dmem_rdata_o
    //    stall 時 pipeline 凍結，第二拍的位址還是同一筆 load；store 不發 stall
    logic load_wait_q;                     // 1：上一拍已經替這筆 load 發過 stall
    always_ff @(posedge clk) begin
        if (!rst_n) load_wait_q <= 1'b0;
        else        load_wait_q <= dmem_stall_o;
    end
    assign dmem_stall_o = dmem_req_i && !dmem_we_i && !load_wait_q;

    // 5. 寫入：正緣觸發，reset 期間不寫（用 always：mem 在 initial 也會被寫入）
    always @(posedge clk) begin
        if (rst_n && dmem_we_i) begin
            // 傳輸必須對齊、不能比 32 位元寬（core 已擋掉不對齊的 store，這裡防接錯訊號）
            if (dmem_size_i > 3'b010 || (dmem_size_i == 3'b001 && dmem_addr_i[0]) ||
                (dmem_size_i == 3'b010 && dmem_addr_i[1:0] != 2'b00))
                $fatal(1, "[ERROR] Illegal store: size %b at 0x%08x", dmem_size_i, dmem_addr_i);
            if (is_dram) begin
                if (dmem_be[0]) mem[word_idx][7:0]   <= dmem_wdata_i[7:0];
                if (dmem_be[1]) mem[word_idx][15:8]  <= dmem_wdata_i[15:8];
                if (dmem_be[2]) mem[word_idx][23:16] <= dmem_wdata_i[23:16];
                if (dmem_be[3]) mem[word_idx][31:24] <= dmem_wdata_i[31:24];
            end else if (is_mmio) begin
                case (mmio_off)
                    8'h08: begin                    // SIM_CHAR：印 1 個字元
                        if (!dmem_be[0])            // sb 寫到 0x09~0x0B、sh 寫到 0x0A
                            $fatal(1, "[ERROR] SIM_CHAR must be written at 0x4000_0008 (byte enable %b)", dmem_be);
                        $write("%c", dmem_wdata_i[7:0]);
                        $fflush();
                    end
                    8'h0C: begin                    // SIM_EXIT：寫入結束碼
                        if (dmem_be != 4'hF)        // 結束碼是 32 位元，只接受 sw
                            $fatal(1, "[ERROR] SIM_EXIT must be written with sw (byte enable %b)", dmem_be);
                        if (dmem_wdata_i != 32'd0)  // 結束碼不是 0：用 $fatal，make 才會停
                            $fatal(1, "[SIM] Program exited with code %0d at cycle %0d",
                                   $signed(dmem_wdata_i), cycle_cnt);
                        $display("\n[SIM] Program exited with code 0 at cycle %0d", cycle_cnt);
                        $finish;
                    end
                    default:                         // 唯讀的 CYCLE_LO/HI 或未定義的偏移
                        $fatal(1, "[ERROR] Store to read-only or undefined MMIO 0x%08x at cycle %0d",
                               dmem_addr_i, cycle_cnt);
                endcase
            end else begin
                $fatal(1, "[ERROR] Store to unmapped address 0x%08x at cycle %0d",
                       dmem_addr_i, cycle_cnt);
            end
        end
    end

    // 6. 預載 .rodata + .data
    initial begin
        for (int i = 0; i < DEPTH_WORDS; i++) mem[i] = 32'd0;
        if (!$value$plusargs("DMEM=%s", dmem_path)) begin
            dmem_path = "dmem.hex";
        end
        $readmemh(dmem_path, mem);
    end

endmodule
