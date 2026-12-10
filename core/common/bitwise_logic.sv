`include "global_defines.sv"

//! @title bitwise_logic
//! @author Aryan Kashem
//! 32-bit bitwise unit: AND, OR, XOR or NOT selected by op_selector.
module bitwise_logic (
    input  logic [`DATA_WIDTH-1:0] in_0,        //! First operand
    input  logic [`DATA_WIDTH-1:0] in_1,        //! Second operand (unused by NOT)
    input  logic [1:0] op_selector, //! 00 AND, 01 OR, 10 XOR, 11 NOT(in_0)
    output logic [`DATA_WIDTH-1:0] out          //! Result
);

always_comb begin
    case (op_selector)
    2'b00: out = (in_0 & in_1);
    2'b01: out = (in_0 | in_1);
    2'b10: out = (in_0 ^ in_1);
    2'b11: out = (~in_0);
    default: out = '0;
    endcase
end

endmodule
