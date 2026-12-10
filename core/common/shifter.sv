`include "global_defines.sv"

//! @title shifter
//! @author Aryan Kashem
//! 32-bit barrel shifter: logical left, logical right or arithmetic right.
module shifter (
    input  logic [`DATA_WIDTH-1:0] in_0,           //! Value to shift
    input  logic [4:0] shift_amount, //! Shift distance, 0 to 31
    input  logic [1:0] op_selector,  //! 00 LSL, 01 LSR, 10 ASR, 11 outputs 0
    output logic [`DATA_WIDTH-1:0] out             //! Shifted value
);

always_comb begin
    case (op_selector)
    2'b00: out = (in_0 << shift_amount);
    2'b01: out = (in_0 >> shift_amount);
    2'b10: out = ($signed(in_0) >>> shift_amount);
    default: out = '0;
    endcase
end

endmodule
