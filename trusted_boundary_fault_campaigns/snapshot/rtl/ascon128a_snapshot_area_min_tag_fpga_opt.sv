`timescale 1ns / 1ps
/*
 * ascon128a_snapshot_area_min_tag_fpga_opt.sv
 *
 * Synthesizable FPGA-oriented Ascon-128a encryption core with Snapshot countermeasure.
 *
 * Area-minimized experimental variant:
 *   - Uses forward replay verification with a single shared round datapath.
 *   - Stores S10 and the candidate tag only, then recomputes p11/p12 from S10
 *     and compares the replayed tag against the stored candidate Y3||Y4 projection.
 *   - This is deterministic for the DFA-relevant property of not releasing a
 *     wrong tag, but it no longer claims full 320-bit final-state equality.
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
 * Optimized S10 area-min-tag variant:
 *   - Uses factored Ascon S-box and formula-based round constants.
 *   - Explicitly shares the round datapath.
 *   - Compares the tag-relevant projection Y3||Y4 instead of the post-key-xor tag.
 *   - Does not release the candidate tag until replay verification passes.
 *
 * Expected CT||TAG for the default testbench:
 *   CB34D04660A66DBFBE9C856601F5B8AA51A499B55AC8F7FBEFBC331A613EE9CDFD191750A47F211C0A15ED28173D7CAA
 */

module ascon128a_snapshot_area_min_tag_fpga_opt (
    input  wire         clk,
    input  wire         rst_n,
    input  wire         start,

    input  wire [127:0] key,
    input  wire [127:0] nonce,
    input  wire [255:0] ad,
    input  wire [255:0] pt,

    output reg          done,
    output reg          reject,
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
    localparam ST_FINAL_10      = 5'd16;
    localparam ST_FINAL_LAST2   = 5'd17;
    localparam ST_REPLAY0       = 5'd18;
    localparam ST_REPLAY1       = 5'd19;
    localparam ST_TAG           = 5'd20;
    localparam ST_DONE          = 5'd21;

    reg [4:0]   fsm;
    reg [3:0]   round_idx;
    reg [319:0] S;
    reg [63:0]  K0;
    reg [63:0]  K1;
    reg [319:0] snapshot10;
    reg [127:0] candidate_y34;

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

    function [7:0] p12_const;
        input [3:0] idx;
        begin
            p12_const = {4'hF - idx, idx};
        end
    endfunction

    function [7:0] p8_const;
        input [3:0] idx;
        reg [3:0] rc_idx;
        begin
            rc_idx = idx + 4'd4;
            p8_const = {4'hF - rc_idx, rc_idx};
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

            // Factored bit-sliced Ascon S-box, equivalent to the standard table.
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

    /*
     * Single shared round datapath.  All iterative p[8], p[12], and replay
     * states consume this one combinational result, making sharing explicit
     * for synthesis instead of relying on function-call commoning.
     */
    wire use_p8_round = (fsm == ST_AD0_P8) || (fsm == ST_AD1_P8) ||
                        (fsm == ST_ADPAD_P8) || (fsm == ST_PT0_P8) ||
                        (fsm == ST_PT1_P8);
    wire [3:0] rc_idx = use_p8_round ? (round_idx + 4'd4) : round_idx;
    wire [7:0] round_const_sel = {4'hF - rc_idx, rc_idx};
    wire [319:0] round_out = ascon_round(S, round_const_sel);
    // Tag-relevant projection of the finalization output state.
    // round_y34 equality is equivalent to tag equality under fixed K0/K1
    // and deterministic store64 byte permutation.
    wire [127:0] round_y34 = round_out[127:0];
    wire [127:0] round_tag_from_y34 = {store64(round_out[127:64] ^ K0),
                                       store64(round_out[63:0] ^ K1)};


    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fsm       <= ST_IDLE;
            round_idx <= 4'd0;
            S         <= 320'd0;
            K0        <= 64'd0;
            K1        <= 64'd0;
            snapshot10 <= 320'd0;
            candidate_y34 <= 128'd0;
            done      <= 1'b0;
            ct        <= 256'd0;
            tag       <= 128'd0;
            reject    <= 1'b0;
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
                        reject <= 1'b0;
                        fsm <= ST_INIT_P12;
                    end
                end

                ST_INIT_P12: begin
                    S <= round_out;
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
                    S <= round_out;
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
                    S <= round_out;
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
                    S <= round_out;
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
                    S <= round_out;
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
                    S <= round_out;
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
                    fsm <= ST_FINAL_10;
                end

                ST_FINAL_10: begin
                    S <= round_out;
                    if (round_idx == 4'd9) begin
                        snapshot10 <= round_out;
                        round_idx <= 4'd10;
                        fsm <= ST_FINAL_LAST2;
                    end else begin
                        round_idx <= round_idx + 4'd1;
                    end
                end

                ST_FINAL_LAST2: begin
                    /*
                     * Complete the original finalization path.
                     * When round_idx == 10, execute p11 normally.
                     * When round_idx == 11, compute the candidate tag from
                     * Output12, store only that 128-bit tag, then load S10
                     * for forward replay verification.
                     */
                    if (round_idx == 4'd11) begin
                        candidate_y34 <= round_y34;
                        S <= snapshot10;
                        round_idx <= 4'd10;
                        fsm <= ST_REPLAY0;
                    end else begin
                        S <= round_out;
                        round_idx <= round_idx + 4'd1;
                    end
                end

                ST_REPLAY0: begin
                    /* Replay p11 from the saved S10 checkpoint. */
                    S <= round_out;
                    round_idx <= 4'd11;
                    fsm <= ST_REPLAY1;
                end

                ST_REPLAY1: begin
                    /*
                     * Replay p12 and compare only the DFA-relevant tag value.
                     * If the replayed tag matches the stored candidate Y3||Y4 projection, the
                     * verified tag is released.  Otherwise no faulty tag is output.
                     */
                    if (round_y34 == candidate_y34) begin
                        reject <= 1'b0;
                        tag <= {store64(candidate_y34[127:64] ^ K0),
                               store64(candidate_y34[63:0] ^ K1)};
                        S <= round_out;
                        done <= 1'b1;
                        round_idx <= 4'd0;
                        fsm <= ST_DONE;
                    end else begin
                        reject <= 1'b1;
                        tag <= 128'd0;
                        done <= 1'b1;
                        round_idx <= 4'd0;
                        fsm <= ST_DONE;
                    end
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
