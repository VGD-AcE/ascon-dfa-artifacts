`timescale 1ns / 1ps

module tb_baseline_snapshot_recommended;
    localparam integer CLK_PERIOD_NS = 10;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg start = 1'b0;
    reg [127:0] key;
    reg [127:0] nonce;
    reg [255:0] ad;
    reg [255:0] pt;

    wire done_base;
    wire [255:0] ct_base;
    wire [127:0] tag_base;

    wire done_snap;
    wire reject_snap;
    wire [255:0] ct_snap;
    wire [127:0] tag_snap;

    integer cycles;
    integer lat_base = -1;
    integer lat_snap = -1;

    localparam [255:0] EXPECTED_CT =
        256'hCB34D04660A66DBFBE9C856601F5B8AA51A499B55AC8F7FBEFBC331A613EE9CD;
    localparam [127:0] EXPECTED_TAG =
        128'hFD191750A47F211C0A15ED28173D7CAA;

    ascon128a_base_fpga u_base (
        .clk(clk), .rst_n(rst_n), .start(start),
        .key(key), .nonce(nonce), .ad(ad), .pt(pt),
        .done(done_base), .ct(ct_base), .tag(tag_base)
    );

    ascon128a_snapshot_area_min_tag_fpga_opt u_snapshot (
        .clk(clk), .rst_n(rst_n), .start(start),
        .key(key), .nonce(nonce), .ad(ad), .pt(pt),
        .done(done_snap), .reject(reject_snap),
        .ct(ct_snap), .tag(tag_snap)
    );

    always #(CLK_PERIOD_NS/2) clk = ~clk;

    initial begin
        $dumpfile("baseline_snapshot_recommended.vcd");
        $dumpvars(0, tb_baseline_snapshot_recommended);

        key   = 128'h000102030405060708090A0B0C0D0E0F;
        nonce = 128'h101112131415161718191A1B1C1D1E1F;
        pt    = 256'h202122232425262728292A2B2C2D2E2F303132333435363738393A3B3C3D3E3F;
        ad    = 256'h303132333435363738393A3B3C3D3E3F404142434445464748494A4B4C4D4E4F;

        repeat (5) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;

        repeat (2) @(posedge clk);
        @(negedge clk);
        start = 1'b1;

        @(posedge clk);
        #1;
        cycles = 0;

        @(negedge clk);
        start = 1'b0;

        while ((cycles < 1000) && ((lat_base < 0) || (lat_snap < 0))) begin
            @(posedge clk);
            #1;
            cycles = cycles + 1;
            if (done_base && lat_base < 0)
                lat_base = cycles;
            if (done_snap && lat_snap < 0)
                lat_snap = cycles;
        end

        if (lat_base < 0 || lat_snap < 0) begin
            $display("ERROR: timeout; baseline=%0d snapshot=%0d",
                     lat_base, lat_snap);
            $fatal(1);
        end

        if (ct_base !== EXPECTED_CT || tag_base !== EXPECTED_TAG) begin
            $display("ERROR: baseline CT/TAG mismatch");
            $display("BASE_GOT=%064h%032h", ct_base, tag_base);
            $fatal(1);
        end

        if (reject_snap !== 1'b0) begin
            $display("ERROR: Snapshot unexpectedly rejected clean execution");
            $fatal(1);
        end

        if (ct_snap !== EXPECTED_CT || tag_snap !== EXPECTED_TAG) begin
            $display("ERROR: Snapshot CT/TAG mismatch");
            $display("SNAP_GOT=%064h%032h", ct_snap, tag_snap);
            $fatal(1);
        end

        if ({ct_snap, tag_snap} !== {ct_base, tag_base}) begin
            $display("ERROR: Snapshot output differs from baseline");
            $fatal(1);
        end

        if (lat_base != 74 || lat_snap != 75) begin
            $display("ERROR: expected baseline/snapshot latency 74/75, got %0d/%0d",
                     lat_base, lat_snap);
            $fatal(1);
        end

        $display("BASELINE_OK latency=%0d", lat_base);
        $display("SNAPSHOT_RECOMMENDED_OK latency=%0d reject=%0d",
                 lat_snap, reject_snap);
        $display("PASS: baseline and recommended S10 forward-replay 128-bit tag-projection Snapshot");
        $finish;
    end
endmodule
