`timescale 1ns/1ps
module tb_power;
    parameter integer NVEC = 4;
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

    integer out_fd;
    integer idx;
    integer cycles;
    integer hgen_cycle;

    ascon128a_islock_post_online_f8 dut (
        .clk(clk), .rst_n(rst_n), .start(start),
        .key(key), .lock_key(lock_key), .hk(hk),
        .nonce(nonce), .ad(ad), .pt(pt),
        .done(done), .ct(ct), .tag(tag),
        .hgen_done(hgen_done), .auth_valid(auth_valid)
    );

    always #(CLK_PERIOD_NS/2) clk = ~clk;

    `include "common_vectors.svh"

    task automatic run_one(input integer vector_idx);
        begin
            load_vector(vector_idx);
            @(negedge clk);
            start = 1'b1;
            @(posedge clk);
            #1;
            cycles = 0;
            hgen_cycle = -1;
            @(negedge clk);
            start = 1'b0;

            while (!done && cycles < TIMEOUT_CYCLES) begin
                @(posedge clk);
                #1;
                cycles = cycles + 1;
                if (hgen_done && hgen_cycle < 0)
                    hgen_cycle = cycles;
            end
            if (!done) begin
                $display("ERROR online_f8 timeout vector=%0d", vector_idx);
                $fatal(1);
            end
            if (auth_valid !== 1'b1) begin
                $display("ERROR online_f8 authorization vector=%0d", vector_idx);
                $fatal(1);
            end
            if ((^ct === 1'bx) || (^tag === 1'bx)) begin
                $display("ERROR online_f8 X output vector=%0d", vector_idx);
                $fatal(1);
            end
            if (cycles != 547) begin
                $display("WARNING online_f8 latency vector=%0d got=%0d historical_reference=547",
                         vector_idx, cycles);
            end
            if (hgen_cycle < 0) begin
                $display("ERROR online_f8 missing hgen_done vector=%0d", vector_idx);
                $fatal(1);
            end
            if (vector_idx == 0 && (ct !== EXPECTED_CT0 || tag !== EXPECTED_TAG0)) begin
                $display("ERROR online_f8 known-vector mismatch");
                $fatal(1);
            end
            $fwrite(out_fd, "%0d,%0d,%0d,%064h,%032h,%0d\n",
                    vector_idx, cycles, hgen_cycle, ct, tag, auth_valid);
            @(negedge clk);
        end
    endtask

    initial begin
        out_fd = $fopen("outputs.csv", "w");
        if (out_fd == 0) $fatal(1, "cannot open outputs.csv");
        $fwrite(out_fd, "vector,latency_cycles,hgen_cycle,ct,tag,auth_valid\n");

        lock_key = 80'h0123456789ABCDEFFEDC;
        hk       = 80'h0123456789ABCDEFFEDC;
        key = 0; nonce = 0; ad = 0; pt = 0;

        repeat (5) @(posedge clk);
        @(negedge clk); rst_n = 1'b1;
        repeat (2) @(posedge clk);

        @(negedge clk);
        $dumpfile("activity.vcd");
        $dumpvars(0, dut);

        for (idx = 0; idx < NVEC; idx = idx + 1)
            run_one(idx);

        @(negedge clk);
        $dumpoff;
        $fclose(out_fd);
        $display("PASS online_f8 vectors=%0d", NVEC);
        $finish;
    end
endmodule
