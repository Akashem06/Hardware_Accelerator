`include "global_defines.sv"

//! @title multiplier32
//! @author Aryan Kashem
//! Combinational 32-bit multiplier. Keeps the low 32 bits of the product.
module multiplier32 (
    input  logic [`DATA_WIDTH-1:0] in_0, //! First operand
    input  logic [`DATA_WIDTH-1:0] in_1, //! Second operand
    output logic [`DATA_WIDTH-1:0] out   //! Low 32 bits of in_0 * in_1
);

assign out = in_0 * in_1;

endmodule
