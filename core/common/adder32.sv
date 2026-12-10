`include "global_defines.sv"

//! @title adder32
//! @author Aryan Kashem
//! Combinational 32-bit adder, wraps on overflow.
module adder32 (
    input  logic [`DATA_WIDTH-1:0] in_0, //! First operand
    input  logic [`DATA_WIDTH-1:0] in_1, //! Second operand
    output logic [`DATA_WIDTH-1:0] out   //! in_0 + in_1, modulo 2^32
);

assign out = in_0 + in_1;

endmodule
