
module ifu 
    import core_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,
    input  logic [31:0] pc_add_jmp,
    input  logic [31:0] pc_add_jalr,
    input  pc_src_t     pc_src,
    input  logic        pc_en ,

    output logic [31:0] pc ,
    output logic [31:0] pc_im 
);
    logic [31:0]    pc_next ;
    logic [31:0]    pc_add4 ;
    assign pc_add4  = pc + 4 ;
    assign pc_im    = (!rst_n)? '0 : ( (pc_en)? pc_next : pc ) ;

    always_comb begin : pc_mux
        case (pc_src)
            PC_ADD4:    pc_next = pc_add4 ;
            PC_ADDI:    pc_next = pc_add_jmp ;
            PC_ALU:     pc_next = {pc_add_jalr[31:1],1'b0} ;
            default:    pc_next = pc_add4 ;
        endcase
    end
    // revise to sync reset
    always_ff @(posedge clk ) begin : pc_reg
        if (!rst_n)         pc <= '0 ;
        else if ( pc_en )   pc <= pc_next ;
    end
    
endmodule
