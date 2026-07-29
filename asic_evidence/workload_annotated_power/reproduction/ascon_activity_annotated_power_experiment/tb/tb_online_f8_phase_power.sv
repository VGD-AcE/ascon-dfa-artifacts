`timescale 1ns/1ps
module tb_power;
    localparam integer CLK_PERIOD_NS = 10;
    localparam integer TIMEOUT_CYCLES = 5000;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg start = 1'b0;
    reg [127:0] key;
    reg [79:0] lock_key;
    reg [79:0] hk;
    reg [127:0] nonce;
    reg [255:0] ad;
    reg [255:0] pt;

    wire done;
    wire hgen_done;
    wire auth_valid;
    wire [255:0] ct;
    wire [127:0] tag;

    integer cycles;

    ascon128a_islock_post_online_f8 dut (
        .clk(clk), .rst_n(rst_n), .start(start),
        .key(key), .lock_key(lock_key), .hk(hk),
        .nonce(nonce), .ad(ad), .pt(pt),
        .done(done), .ct(ct), .tag(tag),
        .hgen_done(hgen_done), .auth_valid(auth_valid)
    );

    always #(CLK_PERIOD_NS/2) clk = ~clk;

    `include "common_vectors.svh"

    initial begin
        lock_key = 80'h0123456789ABCDEFFEDC;
        hk       = 80'h0123456789ABCDEFFEDC;
        load_vector(0);

        repeat (5) @(posedge clk);
        @(negedge clk); rst_n = 1'b1;
        repeat (2) @(posedge clk);

`ifdef PHASE_HGEN
        @(negedge clk);
        $dumpfile("activity.vcd");
        $dumpvars(0, dut);
`endif

        @(negedge clk);
        start = 1'b1;
        @(posedge clk);
        #1;
        cycles = 0;
        @(negedge clk);
        start = 1'b0;

`ifdef PHASE_HGEN
        while (!hgen_done && cycles < TIMEOUT_CYCLES) begin
            @(posedge clk);
            #1;
            cycles = cycles + 1;
        end
        if (!hgen_done) $fatal(1, "online_f8 hgen phase timeout");
        @(negedge clk);
        $dumpoff;
        $display("PASS online_f8 hgen phase cycles=%0d", cycles);
        $finish;
`else
        while (!hgen_done && cycles < TIMEOUT_CYCLES) begin
            @(posedge clk);
            #1;
            cycles = cycles + 1;
        end
        if (!hgen_done) $fatal(1, "online_f8 crypto phase prelude timeout");

        @(negedge clk);
        $dumpfile("activity.vcd");
        $dumpvars(0, dut);

        while (!done && cycles < TIMEOUT_CYCLES) begin
            @(posedge clk);
            #1;
            cycles = cycles + 1;
        end
        if (!done) $fatal(1, "online_f8 crypto phase timeout");
        if (ct !== EXPECTED_CT0 || tag !== EXPECTED_TAG0)
            $fatal(1, "online_f8 crypto phase known-vector mismatch");
        @(negedge clk);
        $dumpoff;
        $display("PASS online_f8 crypto phase total_cycles=%0d", cycles);
        $finish;
`endif
    end
endmodule
