package ahb_pkg;
    //  HTRANS
    typedef enum logic [1:0] {
        H_IDLE      = 2'b00,
        H_BUSY      = 2'b01,
        H_NONSEQ    = 2'b10,
        H_SEQ       = 2'b11
    } htrans_t ;

endpackage

