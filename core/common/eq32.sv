`include "global_defines.sv"

//! @title eq32
//! @author Aryan Kashem
//! 32-bit equality check.
module eq32 (
    input  logic [`DATA_WIDTH-1:0] in_0, //! First operand
    input  logic [`DATA_WIDTH-1:0] in_1, //! Second operand
    output logic out      //! 1 when in_0 == in_1
);

assign out = (in_0 == in_1);

endmodule
