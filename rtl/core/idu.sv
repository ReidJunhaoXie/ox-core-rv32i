module idu 
import core_pkg::*;
(
    input logic [31:0]    instruction, 
    // input logic [31:0]    pc,

    output id_ex_t  id_ex,         // pipeline signal

    output logic [4:0]      rf_raddr1,      // to rf
    output logic [4:0]      rf_raddr2,

    output logic [4:0]      rf_waddr,       // to next stage
    output logic [31:0]     imme_ext
    // output logic [31:0]     pc_out
);
    logic [6:0]     opcode ;
    logic [14:12]   funct3 ;
    logic           funct7 ;
    logic [31:7]    imme ;

    assign opcode   = instruction[6:0] ;    
    assign funct3   = instruction[14:12] ;
    assign funct7   = instruction[30] ;
    assign imme     = instruction[31:7] ;

    assign rf_waddr    = instruction[11:7] ;   
    assign rf_raddr1   = instruction[19:15] ; 
    assign rf_raddr2   = instruction[24:20] ;

    // assign pc_out       = pc ;

    imme_src_t  imme_src ;
    // decoder
    decoder u0 (.opcode(opcode),.funct3(funct3),
    .funct7(funct7),.jp(id_ex.jp),.branch(id_ex.branch),.imme_src(imme_src),
    .rf_wen(id_ex.rf_wen),.dm_wen(id_ex.dm_wen),.dm_ren(id_ex.dm_ren),
    .rf_rd_src(id_ex.rf_rd_src),.alub_src(id_ex.alub_src),.alua_src(id_ex.alua_src),.alu_ctrl(id_ex.alu_ctrl)) ;
    assign  id_ex.funct3    =   funct3 ;
    // immegen
    imme_gen u1 (.inst(imme),.imme_src(imme_src),.imme_ext(imme_ext)) ;


endmodule
