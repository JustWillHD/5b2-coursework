
`default_nettype none

module fir_core #(
    parameter integer NTAPS = 8,
    parameter integer ARCH  = 3,           // 0 direct, 1 serial MAC, 2 rotating, 3 rotating + bit-serial
    parameter integer DW    = 8,           
    parameter integer CW    = 8           
) (
    input  wire                 clk,
    input  wire                 rst_n,     
    input  wire                 coef_wr,   
    input  wire                 in_valid,  
    input  wire [1:0]           gain_sel,
    input  wire signed [DW-1:0] din,
    output reg  signed [7:0]    dout,
    output reg                  out_valid, 
    output wire                 ready     
);

    localparam integer PW = DW + CW;               
    localparam integer AW = PW + $clog2(NTAPS) + 1; 
    localparam integer IW = (NTAPS > 1) ? $clog2(NTAPS) : 1;
    localparam integer C_DEF_I = 128 / NTAPS;
    localparam signed [CW-1:0] C_DEFAULT = C_DEF_I[CW-1:0];
    localparam integer LAST_I = NTAPS - 1;

    reg signed [CW-1:0] coef [0:NTAPS-1];
    wire coef_rot;                     
    wire coef_shift = coef_wr & ready;  

    always @(posedge clk) begin : p_coef
        integer k;   
        if (!rst_n) begin
            for (k = 0; k < NTAPS; k = k + 1) coef[k] <= C_DEFAULT;
        end else if (coef_shift | coef_rot) begin
            coef[0] <= coef_shift ? din : coef[NTAPS-1];
            for (k = 1; k < NTAPS; k = k + 1) coef[k] <= coef[k-1];
        end
    end


    reg signed [AW-1:0] y_full;
    reg                 y_valid;
    wire                accept;

    generate
    if (ARCH == 0) begin : g_direct
        reg signed [DW-1:0] x [0:NTAPS-1];       
        reg                 v1;
        reg signed [AW-1:0] sum;
        assign accept = in_valid;
        assign ready  = 1'b1;
        assign coef_rot = 1'b0;

        always @* begin : p_dsum
            integer k;  
            sum = {AW{1'b0}};
            for (k = 0; k < NTAPS; k = k + 1)
                sum = sum + coef[k] * x[k];     
        end

        always @(posedge clk) begin : p_dreg
            integer k;   
            if (!rst_n) begin
                for (k = 0; k < NTAPS; k = k + 1) x[k] <= {DW{1'b0}};
                v1 <= 1'b0; y_valid <= 1'b0; y_full <= {AW{1'b0}};
            end else begin
                v1      <= accept;
                y_valid <= v1;
                if (accept) begin
                    x[0] <= din;
                    for (k = 1; k < NTAPS; k = k + 1) x[k] <= x[k-1];
                end
                if (v1) y_full <= sum;
            end
        end

    end else if (ARCH == 1) begin : g_serial
        reg signed [DW-1:0] x [0:NTAPS-1];
        reg                 busy;
        reg        [IW-1:0] idx;
        reg signed [AW-1:0] acc;
        wire signed [PW-1:0] prod = coef[idx] * x[idx];   
        wire signed [AW-1:0] prod_ext = $signed({{(AW-PW){prod[PW-1]}}, prod});
        localparam [IW-1:0] ILAST = LAST_I[IW-1:0];
        assign ready  = ~busy;
        assign accept = in_valid & ~busy;
        assign coef_rot = 1'b0;

        always @(posedge clk) begin : p_sreg
            integer k;   
            if (!rst_n) begin
                for (k = 0; k < NTAPS; k = k + 1) x[k] <= {DW{1'b0}};
                busy <= 1'b0; idx <= {IW{1'b0}}; acc <= {AW{1'b0}};
                y_valid <= 1'b0; y_full <= {AW{1'b0}};
            end else begin
                y_valid <= 1'b0;
                if (accept) begin
                    x[0] <= din;
                    for (k = 1; k < NTAPS; k = k + 1) x[k] <= x[k-1];
                    busy <= 1'b1;
                    idx  <= {IW{1'b0}};
                    acc  <= {AW{1'b0}};
                end else if (busy) begin
                    if (idx == ILAST) begin
                        busy    <= 1'b0;
                        y_full  <= acc + prod_ext;
                        y_valid <= 1'b1;
                    end else begin
                        acc <= acc + prod_ext;
                        idx <= idx + 1'b1;
                    end
                end
            end
        end
    end else begin : g_rotate
        // ------- Serial MAC with ROTATING registers (ARCH 2) and optionally a
        // ------- BIT-SERIAL multiplier (ARCH 3).
        localparam BITSERIAL = (ARCH == 3);
        localparam integer BW = $clog2(CW);
        localparam integer BMAX_I = CW - 1;
        localparam [BW-1:0] BMAX = BMAX_I[BW-1:0];
        localparam [IW-1:0] TLAST = LAST_I[IW-1:0];
        reg signed [DW-1:0] x [0:NTAPS-1];
        reg                 busy;
        reg        [IW-1:0] tap;
        reg        [BW-1:0] bitc;
        reg signed [AW-1:0] acc;
        reg signed [PW:0]   p;
        wire signed [DW-1:0] x_top = x[NTAPS-1];
        wire signed [CW-1:0] c_top = coef[NTAPS-1];
        wire last_bit = BITSERIAL ? (bitc == 0) : 1'b1;
        wire rot      = busy & last_bit;
        assign coef_rot = rot;
        assign ready    = ~busy;
        assign accept   = in_valid & ~busy;

        wire signed [PW:0]   term   = c_top[bitc] ? {{(PW+1-DW){x_top[DW-1]}}, x_top} : {(PW+1){1'b0}};
        wire signed [PW:0]   p_next = (p <<< 1) + ((bitc == BMAX) ? -term : term);
        wire signed [PW-1:0] p_arr  = c_top * x_top;
        wire signed [AW-1:0] p_ext  = BITSERIAL ? $signed({{(AW-PW-1){p_next[PW]}}, p_next})
                                             : $signed({{(AW-PW){p_arr[PW-1]}}, p_arr});
        wire signed [AW-1:0] acc_next = acc + p_ext;

        always @(posedge clk) begin : p_rreg
            integer k;  
            if (!rst_n) begin
                for (k = 0; k < NTAPS; k = k + 1) x[k] <= {DW{1'b0}};
                busy <= 1'b0; tap <= {IW{1'b0}}; bitc <= BMAX; acc <= {AW{1'b0}};
                p <= {(PW+1){1'b0}}; y_valid <= 1'b0; y_full <= {AW{1'b0}};
            end else begin
                y_valid <= 1'b0;
                if (accept) begin                    // shift a new sample in
                    x[0] <= din;
                    for (k = 1; k < NTAPS; k = k + 1) x[k] <= x[k-1];
                    busy <= 1'b1; tap <= {IW{1'b0}}; bitc <= BMAX;
                    acc  <= {AW{1'b0}}; p <= {(PW+1){1'b0}};
                end else if (busy) begin
                    if (!last_bit) begin             // ARCH 3: next coefficient bit
                        p    <= p_next;
                        bitc <= bitc - 1'b1;
                    end else begin                   // tap finished: accumulate + rotate
                        x[0] <= x[NTAPS-1];
                        for (k = 1; k < NTAPS; k = k + 1) x[k] <= x[k-1];
                        p    <= {(PW+1){1'b0}};
                        bitc <= BMAX;
                        if (tap == TLAST) begin
                            busy    <= 1'b0;
                            y_full  <= acc_next;
                            y_valid <= 1'b1;
                        end else begin
                            acc <= acc_next;
                            tap <= tap + 1'b1;
                        end
                    end
                end
            end
        end
    end
    endgenerate

    wire [2:0]          shamt   = 3'd7 - {1'b0, gain_sel};
    wire signed [AW-1:0] half   = $signed({{(AW-1){1'b0}}, 1'b1}) <<< (shamt - 3'd1);
    wire signed [AW-1:0] y_sh   = (y_full + half) >>> shamt;
    wire signed [7:0]    y_sat  = (y_sh >  127) ?  8'sd127 :
                                  (y_sh < -128) ? -8'sd128 : y_sh[7:0];

    always @(posedge clk) begin
        if (!rst_n) begin
            dout      <= 8'sd0;
            out_valid <= 1'b0;
        end else begin
            out_valid <= y_valid;
            if (y_valid) dout <= y_sat;
        end
    end

endmodule
