`include "global_defines.sv"

//! @title subtractor32
//! @author Aryan Kashem
//! Combinational 32-bit subtractor, wraps on underflow.
module subtractor32 (
    input  logic [`DATA_WIDTH-1:0] in_0, //! Minuend
    input  logic [`DATA_WIDTH-1:0] in_1, //! Subtrahend
    output logic [`DATA_WIDTH-1:0] out   //! in_0 - in_1, modulo 2^32
);

assign out = in_0 - in_1;

endmodule
