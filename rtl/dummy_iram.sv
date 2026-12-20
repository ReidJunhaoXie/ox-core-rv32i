module dummy_iram #(
    parameter int DEPTH_WORDS = 16384 // 64 KB = 16384 x 32-bit
) (
    input  logic        clk,
    input  logic [31:0] imem_addr_i,   // 接 ox_core 的 pc_im：pc 的 D
    output logic [31:0] imem_rdata_o
);

    logic [31:0] mem [0:DEPTH_WORDS-1];
    logic [31:0] addr_q;
    string       imem_path;

    // 同步讀取：正緣收下位址，下一拍送出那個位址的指令
    // pc_im 是 pc 的 D，所以 addr_q 和 pc 在同一個正緣存進同一個值（pc 的鏡像），送出的就是 pc 那道指令
    always_ff @(posedge clk) addr_q <= imem_addr_i;
    assign imem_rdata_o = mem[addr_q[15:2]];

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

