`include "global_defines.sv"

//! @title comparator
//! @author Aryan Kashem
//! Unsigned 32-bit magnitude comparator.
module comparator (
    input  logic [`DATA_WIDTH-1:0] in_0, //! First operand
    input  logic [`DATA_WIDTH-1:0] in_1, //! Second operand
    output logic out_lt,  //! 1 when in_0 < in_1 (unsigned)
    output logic out_gt,  //! 1 when in_0 > in_1 (unsigned)
    output logic out_eq   //! 1 when in_0 == in_1
);

always_comb begin
    out_lt = (in_0 < in_1);
    out_gt = (in_0 > in_1);
    out_eq = (in_0 == in_1);
end

endmodule
