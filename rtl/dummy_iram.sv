module dummy_iram #(
    parameter int DEPTH_WORDS = 16384 // 64 KB = 16384 x 32-bit
) (
    input  logic [31:0] imem_addr_i,
    output logic [31:0] imem_rdata_o
);

    logic [31:0] mem [0:DEPTH_WORDS-1];
    string       imem_path;

    // 組合邏輯取指（對齊當前單拍 IF 設計）
    assign imem_rdata_o = mem[imem_addr_i[15:2]];

    initial begin
        for (int i = 0; i < DEPTH_WORDS; i++) begin
            mem[i] = 32'h0000_0013; // 空白處預填 NOP (addi x0, x0, 0)
        end
        if (!$value$plusargs("IMEM=%s", imem_path)) begin
            imem_path = "imem.hex";
        end
        $readmemh(imem_path, mem);
    end

endmodule

