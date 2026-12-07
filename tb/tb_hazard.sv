// tb_hazard.sv : runs hazard.s (no nops) on ox_core with the hazard / forwarding unit,
//                then checks every register, the data memory and the final PC
//   iverilog -g2012 -o sim/sim.out rtl/core_pkg.sv rtl/decoder.sv rtl/imme_gen.sv rtl/idu.sv rtl/ifu.sv \
//            rtl/shifter.sv rtl/alu_adder.sv rtl/alu.sv rtl/exu.sv rtl/lsu.sv rtl/wbu.sv rtl/reg_file.sv \
//            rtl/hfu.sv rtl/ox_core.sv tb/tb_hazard.sv
//   vvp sim/sim.out                         (run from the repo root, HEX_FILE is relative to it)
`timescale 1ns/1ps

module tb_hazard;

    localparam string HEX_FILE = "test_data/hazard.hex";

    logic        clk = 0;
    logic        reset_n;
    logic [31:0] instr_im, dm_rdata_raw;
    logic [31:0] pc_im, dm_wdata;
    logic [31:0] dm_addr;                   // byte address, word aligned (bits [1:0] are 0)
    logic        dm_wen;
    logic [3:0]  dm_byteen;

    ox_core dut (.*);

    always #5 clk = ~clk;

    // ------------------------------------------------------------------
    // Memories (both read asynchronously, as the core expects)
    // pc_im and dm_addr are byte addresses: bits [9:2] pick one of the 256 words
    // ------------------------------------------------------------------
    logic [31:0] imem [0:255];
    logic [31:0] dmem [0:255];

    assign instr_im     = imem[pc_im[9:2]];
    assign dm_rdata_raw = dmem[dm_addr[9:2]];

    // byte-enable write: only the enabled bytes of the word change
    function automatic logic [31:0] merge(input logic [31:0] old, wd, input logic [3:0] be);
        for (int i = 0; i < 4; i++)
            if (be[i]) old[8 * i +: 8] = wd[8 * i +: 8];
        return old;
    endfunction

    always @(posedge clk)
        if (dm_wen) dmem[dm_addr[9:2]] <= merge(dmem[dm_addr[9:2]], dm_wdata, dm_byteen);

    // ------------------------------------------------------------------
    // How often the hazard unit acted (printed at the end, for information)
    // ------------------------------------------------------------------
    int n_stall = 0;
    always @(posedge clk)
        if (reset_n && dut.stall_pc) n_stall++;

    // ------------------------------------------------------------------
    // Checks
    // ------------------------------------------------------------------
    int errors = 0;

    task automatic check(input string name, input logic [31:0] got, exp);
        if (got !== exp) begin
            errors++;
            $display("[FAIL] %-24s = %h (expected %h)", name, got, exp);
        end
    endtask

    initial begin
        for (int i = 0; i < 256; i++) begin
            imem[i] = 32'h0000_0013;            // nop everywhere outside the program
            dmem[i] = 32'h0;
        end
        $readmemh(HEX_FILE, imem);

        reset_n = 0;
        repeat (2) @(posedge clk);
        #1 reset_n = 1;
        repeat (300) @(posedge clk);            // the program reaches the end loop in about 80 cycles
        #1;

        // registers (the case numbers are the ones in hazard.s)
        check("x1  (7: store data WB)",  dut.u_rf.rf[1],  32'h0000_0011);
        check("x2",                      dut.u_rf.rf[2],  32'h0000_0022);
        check("x3",                      dut.u_rf.rf[3],  32'd7);
        check("x4",                      dut.u_rf.rf[4],  32'd9);
        check("x5  (2: MEM + WB)",       dut.u_rf.rf[5],  32'd2);
        check("x6",                      dut.u_rf.rf[6],  32'd2);
        check("x7  (3: MEM over WB)",    dut.u_rf.rf[7],  32'd2);
        check("x8  (4: x0)",             dut.u_rf.rf[8],  32'd0);
        check("x9",                      dut.u_rf.rf[9],  32'h0000_0055);
        check("x10",                     dut.u_rf.rf[10], 32'd8);
        check("x11 (8: load-use)",       dut.u_rf.rf[11], 32'h0000_0055);
        check("x12 (8: load-use)",       dut.u_rf.rf[12], 32'h0000_0056);
        check("x13 (9: load -> sw)",     dut.u_rf.rf[13], 32'h0000_0055);
        check("x14 (10: load -> beq)",   dut.u_rf.rf[14], 32'h0000_0055);
        check("x15",                     dut.u_rf.rf[15], 32'd3);
        check("x16",                     dut.u_rf.rf[16], 32'd4);
        check("x17 (12: beq not taken)", dut.u_rf.rf[17], 32'd6);
        check("x18 (13: jal link)",      dut.u_rf.rf[18], 32'h0000_0088);
        check("x19 (13: after return)",  dut.u_rf.rf[19], 32'd1);
        check("x20 (13: jalr rs1)",      dut.u_rf.rf[20], 32'h0000_0088);
        check("x21 (14: lui + addi)",    dut.u_rf.rf[21], 32'h1234_5678);
        check("x22 (14: auipc)",         dut.u_rf.rf[22], 32'h0000_00A8);
        check("x23 (14: auipc + 4)",     dut.u_rf.rf[23], 32'h0000_00AC);
        check("x24 (15: lbu)",           dut.u_rf.rf[24], 32'h0000_0078);
        check("x25 (15: load-use)",      dut.u_rf.rf[25], 32'h0000_00F0);
        check("x26 (16: load-use rs2)",  dut.u_rf.rf[26], 32'hFFFF_FFAB);
        check("x27 (17: chain)",         dut.u_rf.rf[27], 32'd8);
        check("x28 (11: load)",          dut.u_rf.rf[28], 32'h0000_0055);
        check("x29",                     dut.u_rf.rf[29], 32'd1);
        check("x30 (11: load + 2)",      dut.u_rf.rf[30], 32'h0000_0056);
        check("x31 (flushed paths)",     dut.u_rf.rf[31], 32'd0);

        // data memory: the five words the program stores, and every other word must still be 0
        check("DM[0x00] (5: sw from MEM)", dmem[0], 32'h0000_0055);
        check("DM[0x0c] (6: address)",     dmem[3], 32'h0000_0055);
        check("DM[0x10] (9: load -> sw)",  dmem[4], 32'h0000_0055);
        check("DM[0x14] (15: sb)",         dmem[5], 32'h0000_0078);
        check("DM[0x18] (7: sw from WB)",  dmem[6], 32'h0000_0011);
        for (int i = 0; i < 256; i++)
            if (i != 0 && i != 3 && i != 4 && i != 5 && i != 6)
                check($sformatf("DM[0x%02h] (no store)", 4 * i), dmem[i], 32'h0);

        // the program ends in "end: j end" at 0xd4; IF also fetches the two instructions behind it
        if (!(pc_im >= 32'hd4 && pc_im <= 32'hdc)) begin
            errors++;
            $display("[FAIL] pc_im = %h (expected the end loop at 0xd4)", pc_im);
        end

        $display("stall cycles: %0d (hazard.s has 5 load-use cases, one stall each)", n_stall);
        if (errors == 0) $display("PASS");
        else             $fatal(1, "FAIL: %0d errors", errors);
        $finish;
    end

endmodule