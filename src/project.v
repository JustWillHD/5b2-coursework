`default_nettype none

module tt_um_example (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

    assign uio_oe  = 8'b0000_0000;
    assign uio_out = 8'b0000_0000;

    reg [7:0] x_n1;
    reg [7:0] x_n2;
    reg [7:0] x_n3;
    reg [7:0] y_reg;

    always @(posedge clk) begin
        if (!rst_n) begin
            x_n1  <= 8'd0;
            x_n2  <= 8'd0;
            x_n3  <= 8'd0;
            y_reg <= 8'd0;
        end else if (ena) begin
            x_n1 <= ui_in;
            x_n2 <= x_n1;
            x_n3 <= x_n2;
            y_reg <= y_next[9:2]; 
        end
    end

    // Mode 0 (uio_in[0] == 0): 4-Tap Weighted Low-Pass Filter
    // Mode 1 (uio_in[0] == 1): High-Pass Difference Filter
    wire [9:0] sum_lpf = {2'b00, ui_in} + {2'b00, x_n1} + {2'b00, x_n2} + {2'b00, x_n3};
    wire [9:0] sum_hpf = ({2'b00, ui_in} << 1) - {2'b00, x_n1} - {2'b00, x_n2} + 10'd512;
    wire [9:0] y_next  = uio_in[0] ? sum_hpf : sum_lpf;

    assign uo_out = y_reg;

    wire _unused = &{uio_in[7:1], 1'b0};

endmodule
