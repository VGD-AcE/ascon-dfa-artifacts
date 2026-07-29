`timescale 1ns / 1ps

module tb_ascon128a_islock_post_online_f8;
    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg start = 1'b0;

    reg [127:0] key;
    reg [79:0]  lock_key;
    reg [79:0]  hk_ok;
    reg [79:0]  hk_bad;
    reg [127:0] nonce;
    reg [255:0] ad;
    reg [255:0] pt;

    wire done_ok, done_bad;
    wire [255:0] ct_ok, ct_bad;
    wire [127:0] tag_ok, tag_bad;
    wire hgen_done_ok, hgen_done_bad;
    wire auth_ok, auth_bad;

    integer cycles;
    integer lat_ok = -1;
    integer lat_bad = -1;
    integer i;
    integer hx;

    localparam [383:0] EXPECTED_CTTAG =
        384'hCB34D04660A66DBFBE9C856601F5B8AA51A499B55AC8F7FBEFBC331A613EE9CDFD191750A47F211C0A15ED28173D7CAA;

    ascon128a_islock_post_online_f8 u_ok (
        .clk(clk), .rst_n(rst_n), .start(start),
        .key(key), .lock_key(lock_key), .hk(hk_ok),
        .nonce(nonce), .ad(ad), .pt(pt),
        .done(done_ok), .ct(ct_ok), .tag(tag_ok),
        .hgen_done(hgen_done_ok), .auth_valid(auth_ok)
    );

    ascon128a_islock_post_online_f8 u_bad (
        .clk(clk), .rst_n(rst_n), .start(start),
        .key(key), .lock_key(lock_key), .hk(hk_bad),
        .nonce(nonce), .ad(ad), .pt(pt),
        .done(done_bad), .ct(ct_bad), .tag(tag_bad),
        .hgen_done(hgen_done_bad), .auth_valid(auth_bad)
    );

    always #5 clk = ~clk;

    initial begin
        $dumpfile("ascon_islock_post_online_f8.vcd");
        $dumpvars(0, tb_ascon128a_islock_post_online_f8);

        key      = 128'h000102030405060708090A0B0C0D0E0F;
        lock_key = 80'h6666AAAAEEEEAAAA6666;
        hk_ok    = 80'h6666AAAAEEEEAAAA6666;
        hk_bad   = 80'h6666AAAAEEEEAAAA6600;
        nonce    = 128'h101112131415161718191A1B1C1D1E1F;
        pt       = 256'h202122232425262728292A2B2C2D2E2F303132333435363738393A3B3C3D3E3F;
        ad       = 256'h303132333435363738393A3B3C3D3E3F404142434445464748494A4B4C4D4E4F;

        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);

        start = 1'b1;
        @(posedge clk);
        start = 1'b0;

        // Same latency convention as the supplied folded-8 testbench:
        // count the accepting start edge as cycle 1.
        cycles = 1;
        while ((cycles < 20000) && ((lat_ok < 0) || (lat_bad < 0))) begin
            @(posedge clk);
            cycles = cycles + 1;
            if (done_ok && lat_ok < 0) lat_ok = cycles;
            if (done_bad && lat_bad < 0) lat_bad = cycles;
        end

        if (lat_ok < 0 || lat_bad < 0) begin
            $display("ERROR: timeout");
            $fatal(1);
        end

        if (!auth_ok || auth_bad) begin
            $display("ERROR: auth_ok=%0d auth_bad=%0d", auth_ok, auth_bad);
            $fatal(1);
        end

        if ({ct_ok, tag_ok} !== EXPECTED_CTTAG) begin
            $display("ERROR: correct hk did not produce standard CT||TAG");
            $display("GOT=%096h", {ct_ok, tag_ok});
            $fatal(1);
        end

        if ({ct_bad, tag_bad} === EXPECTED_CTTAG) begin
            $display("ERROR: wrong hk produced standard CT||TAG");
            $fatal(1);
        end

        if (lat_ok != 547 || lat_bad != 547) begin
            $display("ERROR: expected 547 cycles, got OK=%0d BAD=%0d", lat_ok, lat_bad);
            $fatal(1);
        end

        // Verify that the internally generated H and Hinv are mutual inverses.
        for (i = 0; i < 32; i = i + 1) begin
            hx = u_ok.H_gen[i * 5 +: 5];
            if (u_ok.Hinv_gen[hx * 5 +: 5] !== i[4:0]) begin
                $display("ERROR: H/Hinv mismatch at x=%0d", i);
                $fatal(1);
            end
        end

        $display("POST_ONLINE_F8_OK latency=%0d", lat_ok);
        $display("POST_ONLINE_F8_BAD latency=%0d", lat_bad);
        $display("PASS: complete POST-S-BOX online Folded-8 IS-Lock");
        $finish;
    end
endmodule
