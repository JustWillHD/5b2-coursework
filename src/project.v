`default_nettype none

module tt_um_justwillhd_fir #(
    parameter integer NTAPS = 8,
    parameter integer ARCH  = 3
) (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);

    reg [2:0] wr_sync, vld_sync;
    reg [1:0] gain_s1, gain_s2;

    always @(posedge clk) begin
        if (!rst_n) begin
            gain_s1  <= 2'b00;
            gain_s2  <= 2'b00;
            wr_sync  <= 3'b000;
            vld_sync <= 3'b000;
        end else begin
            wr_sync  <= {wr_sync[1:0],  uio_in[0]};
            vld_sync <= {vld_sync[1:0], uio_in[1]};
            gain_s1  <= uio_in[3:2];
            gain_s2  <= gain_s1;
        end
    end
    wire coef_wr  = wr_sync[1]  & ~wr_sync[2];
    wire in_valid = vld_sync[1] & ~vld_sync[2];

    wire signed [7:0] dout;
    wire              out_valid, ready;

    fir_core #(.NTAPS(NTAPS), .ARCH(ARCH)) u_fir (
        .clk      (clk),
        .rst_n    (rst_n),
        .coef_wr  (coef_wr),
        .in_valid (in_valid),
        .gain_sel (gain_s2),
        .din      (ui_in),
        .dout     (dout),
        .out_valid(out_valid),
        .ready    (ready)
    );

    assign uo_out  = dout;
    assign uio_out = {out_valid, ready, 6'b000000};
    assign uio_oe  = 8'b1100_0000;

    wire _unused = &{ena, uio_in[7:4], 1'b0};

endmodule
