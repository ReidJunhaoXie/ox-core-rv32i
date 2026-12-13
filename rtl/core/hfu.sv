module hfu 
import core_pkg::*;
(
    input   rf_rd_src_t     rf_rd_src_mem,
    input   logic           rf_wen_mem,
    input   logic   [4:0]   rd_mem,
    input   logic           rf_wen_wb,
    input   logic   [4:0]   rd_wb,
    input   logic   [4:0]   rs1_ex,
    input   logic   [4:0]   rs2_ex,

    input   rf_rd_src_t     rf_rd_src_ex,
    input   logic           rf_wen_ex,
    input   logic   [4:0]   rd_ex,
    input   logic   [4:0]   rs1_id,
    input   logic   [4:0]   rs2_id,

    input   pc_src_t        pc_src_ex,

    input                   biu_stall,

    output  logic           forward_mem_a,
    output  logic           forward_mem_b,
    output  logic           forward_wb_a,
    output  logic           forward_wb_b,

    output  logic           flush_id_ex,
    output  logic           flush_if_id,
    output  logic           stall_if_id,
    output  logic           stall_pc,
    output  logic           global_stall
);
    assign  global_stall    =   biu_stall ;
    logic   mem_fwd_a ;
    logic   mem_fwd_b ;
    logic   wb_fwd_a ;
    logic   wb_fwd_b ;
    assign  mem_fwd_a =   (rf_rd_src_mem == RD_ALU)&&rf_wen_mem&&(rd_mem!='0)&&(rd_mem==rs1_ex) ;
    assign  mem_fwd_b =   (rf_rd_src_mem == RD_ALU)&&rf_wen_mem&&(rd_mem!='0)&&(rd_mem==rs2_ex) ;
    assign  wb_fwd_a  =   (rf_wen_wb )&&(rd_wb!='0)&&(rd_wb==rs1_ex) ;
    assign  wb_fwd_b  =   (rf_wen_wb )&&(rd_wb!='0)&&(rd_wb==rs2_ex) ;
    always_comb begin : forward_unit
        forward_mem_a = 1'b0 ; forward_wb_a = 1'b0 ;
        forward_mem_b = 1'b0 ; forward_wb_b = 1'b0 ;
        if( mem_fwd_a )     forward_mem_a   =   1'b1 ;
        else if( wb_fwd_a ) forward_wb_a    =   1'b1 ;

        if( mem_fwd_b )     forward_mem_b   =   1'b1 ;
        else if( wb_fwd_b ) forward_wb_b    =   1'b1 ;

    end

    logic   data_hzd    ;
    assign  data_hzd    =   (rf_rd_src_ex == RD_DM)&&(rf_wen_ex)&&( (rd_ex == rs1_id )||(rd_ex == rs2_id ) ) ; 
    always_comb begin : hazard_unit
        flush_id_ex   =   1'b0 ; flush_if_id   =   1'b0 ;
        stall_if_id   =   1'b0 ; stall_pc      =   1'b0 ;
        if( pc_src_ex  !=   PC_ADD4 ) begin
            flush_if_id   =   1'b1 ;
            flush_id_ex   =   1'b1 ;         
        end
        else if( data_hzd ) begin
            flush_id_ex   =   1'b1 ;
            stall_if_id   =   1'b1 ;
            stall_pc      =   1'b1 ;
        end
    end

endmodule
