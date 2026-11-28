`timescale 1ns/1ps
`default_nettype none

module tb_fir;
    parameter integer NTAPS = 8;
    parameter integer ARCH  = 3;

    reg clk = 1'b0;
    always #10 clk = ~clk; // 50 MHz

    reg rst_n = 1'b0;
    reg [7:0] ui_in  = 8'd0;
    reg [7:0] uio_in = 8'd0; // [0]=coef_wr, [1]=in_valid, [3:2]=gain
    wire [7:0] uo_out;
    wire [7:0] uio_out;
    wire [7:0] uio_oe;

    wire ready     = uio_out[6];
    wire out_valid = uio_out[7];

    tt_um_justwillhd_fir #(
        .NTAPS(NTAPS),
        .ARCH(ARCH)
    ) dut (
        .ui_in  (ui_in),
        .uo_out (uo_out),
        .uio_in (uio_in),
        .uio_out(uio_out),
        .uio_oe (uio_oe),
        .ena    (1'b1),
        .clk    (clk),
        .rst_n  (rst_n)
    );

    // reference model state
    integer coef_ref [0:NTAPS-1];
    integer samp_ref [0:NTAPS-1];
    integer cur_gain = 0;

    integer exp_buf [0:4095];
    integer sent_cnt = 0;
    integer chk_cnt  = 0;
    integer err_cnt  = 0;
    integer rng_seed = 5;
    integer i, n, g;

    function integer calc_ref(input integer gain_val);
        integer idx;
        integer acc;
        integer sh;
        integer res;
        begin
            acc = 0;
            for (idx = 0; idx < NTAPS; idx = idx + 1) begin
                acc = acc + coef_ref[idx] * samp_ref[idx];
            end
            sh  = 7 - gain_val;
            res = (acc + (1 << (sh - 1))) >>> sh;
            if (res > 127)
                res = 127;
            else if (res < -128)
                res = -128;
            calc_ref = res;
        end
    endfunction

    integer dut_y;
    always @(posedge clk) begin
        if (rst_n && out_valid) begin
            dut_y = $signed(uo_out);
            if (dut_y !== exp_buf[chk_cnt]) begin
                $display("Mismatch on output %0d: got %0d, expected %0d", chk_cnt, dut_y, exp_buf[chk_cnt]);
                err_cnt = err_cnt + 1;
            end
            chk_cnt = chk_cnt + 1;
        end
    end

    task pulse_uio(input integer bit_num);
        begin
            @(negedge clk);
            uio_in[bit_num] = 1'b1;
            repeat (4) @(negedge clk);
            uio_in[bit_num] = 1'b0;
            repeat (3) @(negedge clk);
        end
    endtask

    task wait_done;
        begin
            while (chk_cnt != sent_cnt || !ready) begin
                @(negedge clk);
            end
            repeat (3) @(negedge clk);
        end
    endtask

    task change_gain(input integer next_gain);
        begin
            wait_done;
            cur_gain    = next_gain;
            uio_in[3:2] = next_gain[1:0];
            repeat (4) @(negedge clk);
        end
    endtask

    task load_coef(input integer c_val);
        integer idx;
        begin
            ui_in = c_val[7:0];
            pulse_uio(0);
            for (idx = NTAPS - 1; idx > 0; idx = idx - 1) begin
                coef_ref[idx] = coef_ref[idx-1];
            end
            coef_ref[0] = c_val;
        end
    endtask

    task push_sample(input integer x_val);
        integer idx;
        begin
            while (!ready) begin
                @(negedge clk);
            end
            ui_in = x_val[7:0];
            for (idx = NTAPS - 1; idx > 0; idx = idx - 1) begin
                samp_ref[idx] = samp_ref[idx-1];
            end
            samp_ref[0]       = x_val;
            exp_buf[sent_cnt] = calc_ref(cur_gain);
            sent_cnt          = sent_cnt + 1;
            pulse_uio(1);
        end
    endtask

    initial begin
        $dumpfile("tb_fir.vcd");
        $dumpvars(0, tb_fir);
        $display("Running tb_fir (ARCH=%0d, NTAPS=%0d)", ARCH, NTAPS);

        for (i = 0; i < NTAPS; i = i + 1) begin
            coef_ref[i] = 128 / NTAPS;
            samp_ref[i] = 0;
        end

        repeat (5) @(negedge clk);
        rst_n = 1'b1;
        repeat (5) @(negedge clk);

        // 1) step response with default reset coefficients
        for (n = 0; n < 2 * NTAPS; n = n + 1) begin
            push_sample(40);
        end
        wait_done;
        $display("Step test done: %0d checked, %0d errors", chk_cnt, err_cnt);

        // 2) impulse response with custom alternating weights
        change_gain(3);
        for (i = 0; i < NTAPS; i = i + 1) begin
            if (i % 2)
                load_coef(-(10 + 7 * i));
            else
                load_coef(10 + 7 * i);
        end
        for (i = 0; i < NTAPS; i = i + 1) begin
            push_sample(0); // flush delay line
        end
        push_sample(100);
        for (i = 0; i < NTAPS; i = i + 1) begin
            push_sample(0);
        end
        wait_done;
        $display("Impulse test done: %0d checked, %0d errors", chk_cnt, err_cnt);

        // 3) random coefficients and inputs across all gain settings
        for (g = 0; g < 4; g = g + 1) begin
            change_gain(g);
            for (i = 0; i < NTAPS; i = i + 1) begin
                load_coef($random(rng_seed) % 128);
            end
            for (n = 0; n < 20; n = n + 1) begin
                push_sample($random(rng_seed) % 128);
            end
        end
        wait_done;
        $display("Random gain sweep done: %0d checked, %0d errors", chk_cnt, err_cnt);

        // 4) positive and negative saturation checks
        change_gain(3);
        for (i = 0; i < NTAPS; i = i + 1) begin
            load_coef(127);
        end
        for (n = 0; n < NTAPS + 2; n = n + 1) begin
            push_sample(127);
        end
        for (n = 0; n < NTAPS + 2; n = n + 1) begin
            push_sample(-128);
        end
        wait_done;
        $display("Saturation test done: %0d checked, %0d errors", chk_cnt, err_cnt);

        if (err_cnt == 0 && chk_cnt == sent_cnt) begin
            $display("PASS (%0d outputs matched)", chk_cnt);
        end else begin
            $display("FAIL (%0d errors out of %0d checked, %0d sent)", err_cnt, chk_cnt, sent_cnt);
        end
        $finish;
    end

    // watchdog
    initial begin
        #10_000_000;
        $display("TIMEOUT: sent %0d, checked %0d", sent_cnt, chk_cnt);
        $finish;
    end
endmodule