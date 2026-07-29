`timescale 1ns/1ps
module tb_power;
    parameter integer NVEC = 4;
    localparam integer CLK_PERIOD_NS = 10;
    localparam integer TIMEOUT_CYCLES = 2000;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg start = 1'b0;
    reg [127:0] key;
    reg [127:0] nonce;
    reg [255:0] ad;
    reg [255:0] pt;

    wire done;
    wire reject;
    wire [255:0] ct;
    wire [127:0] tag;

    integer out_fd;
    integer idx;
    integer cycles;

    ascon128a_snapshot_area_min_tag_fpga_opt dut (
        .clk(clk), .rst_n(rst_n), .start(start),
        .key(key), .nonce(nonce), .ad(ad), .pt(pt),
        .done(done), .reject(reject), .ct(ct), .tag(tag)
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
            @(negedge clk);
            start = 1'b0;

            while (!done && cycles < TIMEOUT_CYCLES) begin
                @(posedge clk);
                #1;
                cycles = cycles + 1;
            end
            if (!done) begin
                $display("ERROR snapshot timeout vector=%0d", vector_idx);
                $fatal(1);
            end
            if (reject !== 1'b0) begin
                $display("ERROR snapshot reject vector=%0d reject=%b", vector_idx, reject);
                $fatal(1);
            end
            if ((^ct === 1'bx) || (^tag === 1'bx)) begin
                $display("ERROR snapshot X output vector=%0d", vector_idx);
                $fatal(1);
            end
            if (cycles != 75) begin
                $display("ERROR snapshot latency vector=%0d got=%0d expected=75", vector_idx, cycles);
                $fatal(1);
            end
            if (vector_idx == 0 && (ct !== EXPECTED_CT0 || tag !== EXPECTED_TAG0)) begin
                $display("ERROR snapshot known-vector mismatch");
                $fatal(1);
            end
            $fwrite(out_fd, "%0d,%0d,%064h,%032h,%0d\n", vector_idx, cycles, ct, tag, reject);
            @(negedge clk);
        end
    endtask

    initial begin
        out_fd = $fopen("outputs.csv", "w");
        if (out_fd == 0) $fatal(1, "cannot open outputs.csv");
        $fwrite(out_fd, "vector,latency_cycles,ct,tag,reject\n");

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
        $display("PASS snapshot vectors=%0d", NVEC);
        $finish;
    end
endmodule
