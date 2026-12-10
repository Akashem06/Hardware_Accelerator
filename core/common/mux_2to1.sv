`include "global_defines.sv"

//! @title mux_2to1
//! @author Aryan Kashem
//! 32-bit 2-input multiplexer.
module mux_2to1 (
    input  logic [`DATA_WIDTH-1:0] in_0,  //! Selected when selector is 0
    input  logic [`DATA_WIDTH-1:0] in_1,  //! Selected when selector is 1
    input  logic selector, //! Input select
    output logic [`DATA_WIDTH-1:0] out    //! Selected input
);

assign out = selector ? in_1 : in_0;

endmodule
