module ahb_biu 
import ahb_pkg::*;
(
    input   logic           clk ,
    input   logic           rst_n ,

    input   logic [31:0]    dm_addr_i ,
    input   logic [31:0]    dm_wdata_i ,
    input   logic [2:0]     dm_size_i ,
    input   logic           dm_wen_i , 

    input   logic [31:0]    h_rdata_i ,
    input   logic           h_resp_i ,

    input   logic           h_ready_i ,
    input   logic           dm_req_i ,

    output  logic           dm_stall_o ,
    output  logic [31:0]    dm_rdata_o ,

    output  logic [31:0]    h_wdata_o ,
    output  logic [31:0]    h_addr_o ,
    output  htrans_t        h_trans_o ,
    output  logic           h_write_o ,
    output  logic [2:0]     h_size_o ,
    output  logic [2:0]     h_burst_o ,
    output  logic [3:0]     h_prot_o ,
    output  logic           h_mastlock_o ,
    
    output  logic           dm_err_o
) ;

// ========= FSM ======================

// biu state 
typedef enum logic  {
    S_ADDR_IDLE = 1'b0,
    S_DATA      = 1'b1
} biu_state_t ;
biu_state_t     c_state  ;
biu_state_t     n_state ;

always_comb begin : state_transfer_logic
    n_state     =   S_ADDR_IDLE ;
    case (c_state)
        S_ADDR_IDLE:    n_state = (h_ready_i && dm_req_i)?  S_DATA : S_ADDR_IDLE ;
        S_DATA:         n_state = (h_ready_i)?         S_ADDR_IDLE : S_DATA ;
        default:        n_state = S_ADDR_IDLE ;
    endcase
end

always_comb begin : output_logic
    dm_stall_o = 1'b0 ; h_trans_o = H_IDLE ;
    case (c_state)
        S_ADDR_IDLE: begin
            if(dm_req_i) begin
                dm_stall_o      = 1'b1 ;
                h_trans_o       = (!rst_n)?  H_IDLE : H_NONSEQ ;
            end
        end
        S_DATA:     dm_stall_o  = (h_ready_i)? 1'b0 : 1'b1 ;
        default:    begin
            dm_stall_o     = 1'b0 ;
            h_trans_o      = H_IDLE ;
         end 
    endcase
end

always_ff @( posedge clk or negedge rst_n ) begin : state_update_logic
    if(!rst_n)  c_state <= S_ADDR_IDLE ;
    else        c_state <= n_state ;
end

// ========= other ======================

logic   _unused_ok ;
assign  _unused_ok      = &{1'b0, dm_size_i[2]} ;

assign  h_wdata_o       = dm_wdata_i ;
assign  h_write_o       = dm_wen_i ;
assign  h_size_o        = {1'b0,dm_size_i[1:0]} ;   // Byte / Half / Word
assign  h_addr_o        = dm_addr_i ;               
assign  h_burst_o       = 3'b000 ;                  // Single
assign  h_prot_o        = 4'b0011 ;                 // Non-cacheable / Non-bufferable / Privileged / Data access
assign  h_mastlock_o    = 1'b0 ;
assign  dm_rdata_o      = h_rdata_i ;
assign  dm_err_o        = (c_state==S_DATA)? h_ready_i && h_resp_i : 1'b0 ;  

endmodule
