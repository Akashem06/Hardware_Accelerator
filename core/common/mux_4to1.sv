`include "global_defines.sv"

//! @title mux_4to1
//! @author Aryan Kashem
//! 32-bit 4-input multiplexer.
module mux_4to1 (
    input  logic [`DATA_WIDTH-1:0] in_0,        //! Selected when selector is 00
    input  logic [`DATA_WIDTH-1:0] in_1,        //! Selected when selector is 01
    input  logic [`DATA_WIDTH-1:0] in_2,        //! Selected when selector is 10
    input  logic [`DATA_WIDTH-1:0] in_3,        //! Selected when selector is 11
    input  logic [1:0] selector, //! Input select
    output logic [`DATA_WIDTH-1:0] out          //! Selected input
);

always_comb begin
    case (selector)
    2'b00: out = in_0;
    2'b01: out = in_1;
    2'b10: out = in_2;
    2'b11: out = in_3;
    default: out = in_0;
    endcase
end

endmodule
