module ahb_interconnect
import ahb_pkg::*;
(
    input   logic           clk ,
    input   logic           rst_n ,

    input   logic [31:0]    h_addr_i ,
    input   htrans_t        h_trans_i ,

    input   logic [31:0]    h_rdata_i_0 ,
    input   logic           h_readyout_i_0 ,
    input   logic           h_resp_i_0 ,
    input   logic [31:0]    h_rdata_i_1 ,
    input   logic           h_readyout_i_1 ,
    input   logic           h_resp_i_1 ,

    output  logic [1:0]     h_sel_o ,
    output  logic           h_ready_o ,
    output  logic           h_resp_o ,
    output  logic [31:0]    h_rdata_o
) ;
//=======decoder=============
    logic   [2:0]   hsel_r ;
    logic           h_sel_def ;
    logic   _unused_ok ;
    assign  _unused_ok  =   & { 1'b0, h_addr_i[11:0] } ;
    always_comb begin : ahb_decoder
        {h_sel_def,h_sel_o} = 3'b000 ;
        if(h_addr_i[31:16]==16'h1000)           h_sel_o[0]  = 1'b1 ; // dm 
        else if(h_addr_i[31:12]==20'h4_0000)    h_sel_o[1]  = 1'b1 ; // mmio
        else                                    h_sel_def   = 1'b1 ; // default
    end

    always_ff @( posedge clk or negedge rst_n ) begin : ahb_register
        if(!rst_n)          hsel_r <= 3'b100 ;
        else if(h_ready_o)  hsel_r <= {h_sel_def,h_sel_o} ;
    end

//========MUX==================
    logic [31:0]    h_rdata_def ;
    logic           h_readyout_def ;
    logic           h_resp_def ;
    always_comb begin : ahb_mux
        case (hsel_r)
            3'b001:     {h_rdata_o,h_ready_o,h_resp_o}  =   {h_rdata_i_0,h_readyout_i_0,h_resp_i_0} ;
            3'b010:     {h_rdata_o,h_ready_o,h_resp_o}  =   {h_rdata_i_1,h_readyout_i_1,h_resp_i_1} ;
            default:    {h_rdata_o,h_ready_o,h_resp_o}  =   {h_rdata_def,h_readyout_def,h_resp_def} ;
        endcase
    end
    
// ========Default Slave FSM=============
typedef enum logic [1:0] {
    S_OKAY      = 2'b00,
    S_ERR_1     = 2'b01,
    S_ERR_2     = 2'b10
} def_state_t ;
def_state_t     n_state ;
def_state_t     c_state ;
always_comb begin : def_output_logic
    {h_rdata_def,h_readyout_def,h_resp_def} =   {32'b0,1'b1,1'b0} ;
    case (c_state)
        S_OKAY:     {h_readyout_def,h_resp_def} =   {1'b1,1'b0} ;
        S_ERR_1:    {h_readyout_def,h_resp_def} =   {1'b0,1'b1} ;
        S_ERR_2:    {h_readyout_def,h_resp_def} =   {1'b1,1'b1} ;
        default:    {h_readyout_def,h_resp_def} =   {1'b1,1'b0} ;
    endcase
end
always_comb begin : def_state_transfer
    case (c_state)
        S_OKAY:     n_state = (h_ready_o && h_sel_def && (h_trans_i==H_NONSEQ||h_trans_i==H_SEQ))? S_ERR_1 : S_OKAY ;
        S_ERR_1:    n_state = S_ERR_2 ;
        S_ERR_2:    n_state = (h_ready_o && h_sel_def && (h_trans_i==H_NONSEQ||h_trans_i==H_SEQ))? S_ERR_1 : S_OKAY ;
        default:    n_state = S_OKAY ;
    endcase
end
always_ff @( posedge clk or negedge rst_n  ) begin : def_state_update
    if(!rst_n)      c_state <= S_OKAY ;
    else            c_state <= n_state ;
end

endmodule
