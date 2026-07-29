`timescale 1ns / 1ps
/*
 * ascon128a_base_fpga_opt.sv
 *
 * Synthesizable FPGA-oriented Ascon-128a encryption core.
 * Optimized baseline version for fair comparison with Snapshot cores.
 *
 * Scope:
 *   - Fixed interface for 16-byte key, 16-byte nonce, 32-byte AD, 32-byte PT.
 *   - Iterative architecture: one Ascon round per clock cycle.
 *   - No printf, no clock_gettime, no file I/O, no dynamic memory.
 *   - Suitable as a small FPGA baseline for comparing defense mechanisms.
 *
 * Byte convention:
 *   External ports use normal hex order, e.g.
 *     key = 128'h000102030405060708090A0B0C0D0E0F
 *   Internal Ascon words follow the C implementation's loadbytes/storebytes
 *   little-endian convention.
 *
 * Expected CT||TAG for the default testbench:
 *   CB34D04660A66DBFBE9C856601F5B8AA51A499B55AC8F7FBEFBC331A613EE9CDFD191750A47F211C0A15ED28173D7CAA
 */

module ascon128a_base_fpga (
    input  wire         clk,
    input  wire         rst_n,
    input  wire         start,

    input  wire [127:0] key,
    input  wire [127:0] nonce,
    input  wire [255:0] ad,
    input  wire [255:0] pt,

    output reg          done,
    output reg  [255:0] ct,
    output reg  [127:0] tag
);

    localparam [63:0] ASCON_128A_IV = 64'h00001000808C0001;

    localparam ST_IDLE          = 5'd0;
    localparam ST_INIT_P12      = 5'd1;
    localparam ST_INIT_KEY_XOR  = 5'd2;
    localparam ST_AD0_ABSORB    = 5'd3;
    localparam ST_AD0_P8        = 5'd4;
    localparam ST_AD1_ABSORB    = 5'd5;
    localparam ST_AD1_P8        = 5'd6;
    localparam ST_ADPAD_ABSORB  = 5'd7;
    localparam ST_ADPAD_P8      = 5'd8;
    localparam ST_DSEP          = 5'd9;
    localparam ST_PT0_ABSORB    = 5'd10;
    localparam ST_PT0_P8        = 5'd11;
    localparam ST_PT1_ABSORB    = 5'd12;
    localparam ST_PT1_P8        = 5'd13;
    localparam ST_PTPAD         = 5'd14;
    localparam ST_FINAL_KEY_XOR = 5'd15;
    localparam ST_FINAL_P12     = 5'd16;
    localparam ST_TAG           = 5'd17;
    localparam ST_DONE          = 5'd18;

    reg [4:0]   fsm;
    reg [3:0]   round_idx;
    reg [319:0] S;
    reg [63:0]  K0;
    reg [63:0]  K1;

    function [63:0] ror64;
        input [63:0] x;
        input integer n;
        begin
            if (n == 0)
                ror64 = x;
            else
                ror64 = (x >> n) | (x << (64 - n));
        end
    endfunction

    function [63:0] load64;
        input [63:0] be;
        begin
            load64 = {be[7:0], be[15:8], be[23:16], be[31:24],
                      be[39:32], be[47:40], be[55:48], be[63:56]};
        end
    endfunction

    function [63:0] store64;
        input [63:0] le;
        begin
            store64 = {le[7:0], le[15:8], le[23:16], le[31:24],
                       le[39:32], le[47:40], le[55:48], le[63:56]};
        end
    endfunction

    function [7:0] round_const;
        input       use_p8;
        input [3:0] idx;
        reg   [3:0] rc_idx;
        begin
            /*
             * Ascon round constants follow the pattern:
             *   p12: F0, E1, D2, C3, B4, A5, 96, 87, 78, 69, 5A, 4B
             *   p8 :                 B4, A5, 96, 87, 78, 69, 5A, 4B
             * For p8, idx is shifted by four positions in the p12 sequence.
             */
            rc_idx = use_p8 ? (idx + 4'd4) : idx;
            round_const = {4'hF - rc_idx, rc_idx};
        end
    endfunction

    function [319:0] ascon_round;
        input [319:0] st;
        input [7:0]   C;
        reg [63:0] x0, x1, x2, x3, x4;
        reg [63:0] t0, t1, t2, t3, t4;
        begin
            x0 = st[319:256];
            x1 = st[255:192];
            x2 = st[191:128] ^ {56'd0, C};
            x3 = st[127:64];
            x4 = st[63:0];

            /*
             * Standard factored bit-sliced Ascon S-box.
             * This is functionally equivalent to the ANF implementation in
             * the original baseline, but exposes fewer independent AND terms
             * to synthesis and is usually friendlier to 6-input LUT mapping.
             */
            x0 = x0 ^ x4;
            x4 = x4 ^ x3;
            x2 = x2 ^ x1;

            t0 = ~x0;
            t1 = ~x1;
            t2 = ~x2;
            t3 = ~x3;
            t4 = ~x4;

            t0 = t0 & x1;
            t1 = t1 & x2;
            t2 = t2 & x3;
            t3 = t3 & x4;
            t4 = t4 & x0;

            x0 = x0 ^ t1;
            x1 = x1 ^ t2;
            x2 = x2 ^ t3;
            x3 = x3 ^ t4;
            x4 = x4 ^ t0;

            x1 = x1 ^ x0;
            x0 = x0 ^ x4;
            x3 = x3 ^ x2;
            x2 = ~x2;

            x0 = x0 ^ ror64(x0, 19) ^ ror64(x0, 28);
            x1 = x1 ^ ror64(x1, 61) ^ ror64(x1, 39);
            x2 = x2 ^ ror64(x2, 1)  ^ ror64(x2, 6);
            x3 = x3 ^ ror64(x3, 10) ^ ror64(x3, 17);
            x4 = x4 ^ ror64(x4, 7)  ^ ror64(x4, 41);

            ascon_round = {x0, x1, x2, x3, x4};
        end
    endfunction

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fsm       <= ST_IDLE;
            round_idx <= 4'd0;
            S         <= 320'd0;
            K0        <= 64'd0;
            K1        <= 64'd0;
            done      <= 1'b0;
            ct        <= 256'd0;
            tag       <= 128'd0;
        end else begin
            case (fsm)
                ST_IDLE: begin
                    done <= 1'b0;
                    if (start) begin
                        K0 <= load64(key[127:64]);
                        K1 <= load64(key[63:0]);
                        S  <= {
                            ASCON_128A_IV,
                            load64(key[127:64]),
                            load64(key[63:0]),
                            load64(nonce[127:64]),
                            load64(nonce[63:0])
                        };
                        round_idx <= 4'd0;
                        ct <= 256'd0;
                        tag <= 128'd0;
                        fsm <= ST_INIT_P12;
                    end
                end

                ST_INIT_P12: begin
                    S <= ascon_round(S, round_const(1'b0, round_idx));
                    if (round_idx == 4'd11) begin
                        round_idx <= 4'd0;
                        fsm <= ST_INIT_KEY_XOR;
                    end else begin
                        round_idx <= round_idx + 4'd1;
                    end
                end

                ST_INIT_KEY_XOR: begin
                    S[127:64] <= S[127:64] ^ K0;
                    S[63:0]   <= S[63:0] ^ K1;
                    fsm <= ST_AD0_ABSORB;
                end

                ST_AD0_ABSORB: begin
                    S[319:256] <= S[319:256] ^ load64(ad[255:192]);
                    S[255:192] <= S[255:192] ^ load64(ad[191:128]);
                    round_idx <= 4'd0;
                    fsm <= ST_AD0_P8;
                end

                ST_AD0_P8: begin
                    S <= ascon_round(S, round_const(1'b1, round_idx));
                    if (round_idx == 4'd7) begin
                        round_idx <= 4'd0;
                        fsm <= ST_AD1_ABSORB;
                    end else begin
                        round_idx <= round_idx + 4'd1;
                    end
                end

                ST_AD1_ABSORB: begin
                    S[319:256] <= S[319:256] ^ load64(ad[127:64]);
                    S[255:192] <= S[255:192] ^ load64(ad[63:0]);
                    round_idx <= 4'd0;
                    fsm <= ST_AD1_P8;
                end

                ST_AD1_P8: begin
                    S <= ascon_round(S, round_const(1'b1, round_idx));
                    if (round_idx == 4'd7) begin
                        round_idx <= 4'd0;
                        fsm <= ST_ADPAD_ABSORB;
                    end else begin
                        round_idx <= round_idx + 4'd1;
                    end
                end

                ST_ADPAD_ABSORB: begin
                    S[319:256] <= S[319:256] ^ 64'h0000000000000001;
                    round_idx <= 4'd0;
                    fsm <= ST_ADPAD_P8;
                end

                ST_ADPAD_P8: begin
                    S <= ascon_round(S, round_const(1'b1, round_idx));
                    if (round_idx == 4'd7) begin
                        round_idx <= 4'd0;
                        fsm <= ST_DSEP;
                    end else begin
                        round_idx <= round_idx + 4'd1;
                    end
                end

                ST_DSEP: begin
                    S[63:0] <= S[63:0] ^ 64'h8000000000000000;
                    fsm <= ST_PT0_ABSORB;
                end

                ST_PT0_ABSORB: begin
                    ct[255:192] <= store64(S[319:256] ^ load64(pt[255:192]));
                    ct[191:128] <= store64(S[255:192] ^ load64(pt[191:128]));
                    S[319:256]  <= S[319:256] ^ load64(pt[255:192]);
                    S[255:192]  <= S[255:192] ^ load64(pt[191:128]);
                    round_idx <= 4'd0;
                    fsm <= ST_PT0_P8;
                end

                ST_PT0_P8: begin
                    S <= ascon_round(S, round_const(1'b1, round_idx));
                    if (round_idx == 4'd7) begin
                        round_idx <= 4'd0;
                        fsm <= ST_PT1_ABSORB;
                    end else begin
                        round_idx <= round_idx + 4'd1;
                    end
                end

                ST_PT1_ABSORB: begin
                    ct[127:64] <= store64(S[319:256] ^ load64(pt[127:64]));
                    ct[63:0]   <= store64(S[255:192] ^ load64(pt[63:0]));
                    S[319:256] <= S[319:256] ^ load64(pt[127:64]);
                    S[255:192] <= S[255:192] ^ load64(pt[63:0]);
                    round_idx <= 4'd0;
                    fsm <= ST_PT1_P8;
                end

                ST_PT1_P8: begin
                    S <= ascon_round(S, round_const(1'b1, round_idx));
                    if (round_idx == 4'd7) begin
                        round_idx <= 4'd0;
                        fsm <= ST_PTPAD;
                    end else begin
                        round_idx <= round_idx + 4'd1;
                    end
                end

                ST_PTPAD: begin
                    S[319:256] <= S[319:256] ^ 64'h0000000000000001;
                    fsm <= ST_FINAL_KEY_XOR;
                end

                ST_FINAL_KEY_XOR: begin
                    S[191:128] <= S[191:128] ^ K0;
                    S[127:64]  <= S[127:64] ^ K1;
                    round_idx <= 4'd0;
                    fsm <= ST_FINAL_P12;
                end

                ST_FINAL_P12: begin
                    S <= ascon_round(S, round_const(1'b0, round_idx));
                    if (round_idx == 4'd11) begin
                        round_idx <= 4'd0;
                        fsm <= ST_TAG;
                    end else begin
                        round_idx <= round_idx + 4'd1;
                    end
                end

                ST_TAG: begin
                    tag[127:64] <= store64(S[127:64] ^ K0);
                    tag[63:0]   <= store64(S[63:0] ^ K1);
                    done <= 1'b1;
                    fsm <= ST_DONE;
                end

                ST_DONE: begin
                    if (!start) begin
                        fsm <= ST_IDLE;
                    end
                end

                default: begin
                    fsm <= ST_IDLE;
                end
            endcase
        end
    end

endmodule
