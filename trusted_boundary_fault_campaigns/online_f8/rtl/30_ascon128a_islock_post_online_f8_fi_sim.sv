`timescale 1ns / 1ps
/*
 * Complete single-configuration, native-Yosys-compatible IS-Lock implementation:
 *   - shared H
 *   - POST-S-BOX insertion
 *   - online/internal H and H^-1 generation
 *   - PRESENT-80 PRG + rejection-sampled Fisher-Yates
 *   - Folded-8 H/H^-1 application
 *   - 80-bit hk == lock_key authorization check
 *
 * Excluded by specialization:
 *   - external/offline H ports
 *   - PRE-S-BOX path
 *   - alternative folding widths
 *   - debug H/Hinv output ports
 */
module ascon128a_islock_post_online_f8_fi_sim (
    input  wire         clk,
    input  wire         rst_n,
    input  wire         start,
    input  wire [127:0] key,
    input  wire [79:0]  lock_key,
    input  wire [79:0]  hk,
    input  wire [127:0] nonce,
    input  wire [255:0] ad,
    input  wire [255:0] pt,

    // Simulation-only trusted-boundary fault controls.
    input  wire         fi_enable,
    input  wire [3:0]   fi_core_mode,
    input  wire [2:0]   fi_gen_mode,
    input  wire [5:0]   fi_index,
    input  wire [5:0]   fi_bit,

    output reg          done,
    output reg  [255:0] ct,
    output reg  [127:0] tag,
    output wire         hgen_done,
    output wire         auth_valid,
    output wire         debug_auth_raw,
    output wire [159:0] debug_H,
    output wire [159:0] debug_Hinv,
    output wire [4:0]   debug_fsm,
    output wire [3:0]   debug_hgen_state,
    output reg          fi_core_fired,
    output wire         fi_gen_fired
);

    localparam [63:0] ASCON_128A_IV = 64'h00001000808C0001;

    localparam [3:0] CORE_NONE             = 4'd0;
    localparam [3:0] CORE_AUTH_FORCE_PASS  = 4'd1;
    localparam [3:0] CORE_AUTH_FORCE_FAIL  = 4'd2;
    localparam [3:0] CORE_SKIP_H           = 4'd3;
    localparam [3:0] CORE_FORCE_HINV       = 4'd4;
    localparam [3:0] CORE_H_ENTRY_FLIP     = 4'd5;
    localparam [3:0] CORE_HINV_ENTRY_FLIP  = 4'd6;

    function automatic [63:0] ror64(input [63:0] x, input integer n);
        begin
            if (n == 0)
                ror64 = x;
            else
                ror64 = (x >> n) | (x << (64 - n));
        end
    endfunction

    function automatic [63:0] load64(input [63:0] be);
        begin
            load64 = {be[7:0], be[15:8], be[23:16], be[31:24],
                      be[39:32], be[47:40], be[55:48], be[63:56]};
        end
    endfunction

    function automatic [63:0] store64(input [63:0] le);
        begin
            store64 = {le[7:0], le[15:8], le[23:16], le[31:24],
                       le[39:32], le[47:40], le[55:48], le[63:56]};
        end
    endfunction

    function automatic [7:0] p12_const(input [3:0] idx);
        begin
            /*
             * Ascon round constants for p12:
             * F0, E1, D2, C3, B4, A5, 96, 87, 78, 69, 5A, 4B
             */
            p12_const = {4'hF - idx, idx};
        end
    endfunction

    function automatic [7:0] p8_const(input [3:0] idx);
        reg [3:0] rc_idx;
        begin
            /*
             * p8 uses the last eight constants of p12, i.e. indices 4..11.
             */
            rc_idx = idx + 4'd4;
            p8_const = {4'hF - rc_idx, rc_idx};
        end
    endfunction

    function automatic [319:0] ascon_round(input [319:0] st, input [7:0] C);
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
             * Functionally equivalent to the previous ANF implementation.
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

    function automatic [159:0] flip_perm_entry(
        input [159:0] T,
        input [5:0] entry_index,
        input [5:0] bit_index
    );
        reg [159:0] tmp;
        integer absolute_bit;
        begin
            tmp = T;
            if ((entry_index < 6'd32) && (bit_index < 6'd5)) begin
                absolute_bit = entry_index * 5 + bit_index;
                tmp[absolute_bit] = ~tmp[absolute_bit];
            end
            flip_perm_entry = tmp;
        end
    endfunction

    function automatic [4:0] perm_get(input [159:0] T, input [4:0] idx);
        begin
            perm_get = T[idx * 5 +: 5];
        end
    endfunction

    localparam [63:0] DOMAIN_CONST = 64'h504F535453424F58; // "POSTSBOX"
    localparam integer SEG_WIDTH = 8;

    localparam ST_IDLE          = 5'd0;
    localparam ST_HGEN_START    = 5'd1;
    localparam ST_HGEN_WAIT     = 5'd2;
    localparam ST_LOAD          = 5'd3;
    localparam ST_INIT_P12      = 5'd4;
    localparam ST_INIT_KEY_XOR  = 5'd5;
    localparam ST_AD0_ABSORB    = 5'd6;
    localparam ST_AD0_P8        = 5'd7;
    localparam ST_AD1_ABSORB    = 5'd8;
    localparam ST_AD1_P8        = 5'd9;
    localparam ST_ADPAD_ABSORB  = 5'd10;
    localparam ST_ADPAD_P8      = 5'd11;
    localparam ST_DSEP          = 5'd12;
    localparam ST_PT0_ABSORB    = 5'd13;
    localparam ST_PT0_P8        = 5'd14;
    localparam ST_PT1_ABSORB    = 5'd15;
    localparam ST_PT1_P8        = 5'd16;
    localparam ST_PTPAD         = 5'd17;
    localparam ST_FINAL_KEY_XOR = 5'd18;
    localparam ST_FINAL_P12     = 5'd19;
    localparam ST_ISLOCK_H      = 5'd20;
    localparam ST_ISLOCK_HINV   = 5'd21;
    localparam ST_ISLOCK_PL     = 5'd23;
    localparam ST_TAG           = 5'd24;
    localparam ST_DONE          = 5'd25;

    reg [4:0]   fsm;
    reg [3:0]   round_idx;
    reg [2:0]   seg_idx;
    reg [319:0] S;
    reg [63:0]  K0;
    reg [63:0]  K1;
    reg         hgen_start;

    wire [159:0] H_gen;
    wire [159:0] Hinv_gen;
    wire         hgen_done_int;
    wire         hgen_fi_fired_int;
    wire [3:0]   hgen_debug_state_int;

    wire auth_raw = (hk == lock_key);
    wire auth_effective =
        (fi_enable && (fi_core_mode == CORE_AUTH_FORCE_PASS)) ? 1'b1 :
        (fi_enable && (fi_core_mode == CORE_AUTH_FORCE_FAIL)) ? 1'b0 :
        auth_raw;

    wire [159:0] H_effective =
        (fi_enable && (fi_core_mode == CORE_H_ENTRY_FLIP)) ?
        flip_perm_entry(H_gen, fi_index, fi_bit) : H_gen;

    wire [159:0] Hinv_effective =
        (fi_enable && (fi_core_mode == CORE_HINV_ENTRY_FLIP)) ?
        flip_perm_entry(Hinv_gen, fi_index, fi_bit) : Hinv_gen;

    islock_present_hgen_fi_sim u_hgen (
        .clk(clk),
        .rst_n(rst_n),
        .start(hgen_start),
        .lock_key(lock_key),
        .nonce(nonce),
        .domain_const(DOMAIN_CONST),
        .fi_enable(fi_enable),
        .fi_mode(fi_gen_mode),
        .fi_index(fi_index),
        .fi_bit(fi_bit),
        .done(hgen_done_int),
        .H(H_gen),
        .Hinv(Hinv_gen),
        .fi_fired(hgen_fi_fired_int),
        .debug_state(hgen_debug_state_int)
    );

    assign auth_valid       = auth_effective;
    assign debug_auth_raw   = auth_raw;
    assign hgen_done        = hgen_done_int;
    assign debug_H          = H_effective;
    assign debug_Hinv       = Hinv_effective;
    assign debug_fsm        = fsm;
    assign debug_hgen_state = hgen_debug_state_int;
    assign fi_gen_fired     = hgen_fi_fired_int;

    function automatic [319:0] post_sbox_only(input [319:0] st, input [7:0] C);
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

            post_sbox_only = {x0, x1, x2, x3, x4};
        end
    endfunction

    function automatic [319:0] linear_layer_only(input [319:0] st);
        reg [63:0] y0, y1, y2, y3, y4;
        reg [63:0] x0, x1, x2, x3, x4;
        begin
            y0 = st[319:256];
            y1 = st[255:192];
            y2 = st[191:128];
            y3 = st[127:64];
            y4 = st[63:0];

            x0 = y0 ^ ror64(y0, 19) ^ ror64(y0, 28);
            x1 = y1 ^ ror64(y1, 61) ^ ror64(y1, 39);
            x2 = y2 ^ ror64(y2, 1)  ^ ror64(y2, 6);
            x3 = y3 ^ ror64(y3, 10) ^ ror64(y3, 17);
            x4 = y4 ^ ror64(y4, 7)  ^ ror64(y4, 41);

            linear_layer_only = {x0, x1, x2, x3, x4};
        end
    endfunction

    function automatic [319:0] apply_perm_segment8(
        input [319:0] st,
        input [159:0] T,
        input [2:0]   segment
    );
        reg [63:0] x0, x1, x2, x3, x4;
        reg [4:0]  x;
        reg [4:0]  y;
        integer j;
        integer col;
        integer sh;
        begin
            x0 = st[319:256];
            x1 = st[255:192];
            x2 = st[191:128];
            x3 = st[127:64];
            x4 = st[63:0];

            for (j = 0; j < SEG_WIDTH; j = j + 1) begin
                col = segment * SEG_WIDTH + j;
                sh = 63 - col;
                x = {x0[sh], x1[sh], x2[sh], x3[sh], x4[sh]};
                y = perm_get(T, x);
                x0[sh] = y[4];
                x1[sh] = y[3];
                x2[sh] = y[2];
                x3[sh] = y[1];
                x4[sh] = y[0];
            end

            apply_perm_segment8 = {x0, x1, x2, x3, x4};
        end
    endfunction

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fsm        <= ST_IDLE;
            round_idx  <= 4'd0;
            seg_idx    <= 3'd0;
            S          <= 320'd0;
            K0         <= 64'd0;
            K1         <= 64'd0;
            hgen_start <= 1'b0;
            done       <= 1'b0;
            ct         <= 256'd0;
            tag        <= 128'd0;
            fi_core_fired <= 1'b0;
        end else begin
            hgen_start <= 1'b0;

            case (fsm)
                ST_IDLE: begin
                    done <= 1'b0;
                    if (start) begin
                        fi_core_fired <= 1'b0;
                        ct <= 256'd0;
                        tag <= 128'd0;
                        hgen_start <= 1'b1;
                        fsm <= ST_HGEN_START;
                    end
                end

                ST_HGEN_START: begin
                    hgen_start <= 1'b1;
                    fsm <= ST_HGEN_WAIT;
                end

                ST_HGEN_WAIT: begin
                    hgen_start <= 1'b0;
                    if (hgen_done_int) begin
                        fsm <= ST_LOAD;
                    end
                end

                ST_LOAD: begin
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
                    fsm <= ST_INIT_P12;
                end

                ST_INIT_P12: begin
                    S <= ascon_round(S, p12_const(round_idx));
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
                    S <= ascon_round(S, p8_const(round_idx));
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
                    S <= ascon_round(S, p8_const(round_idx));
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
                    S <= ascon_round(S, p8_const(round_idx));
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
                    S <= ascon_round(S, p8_const(round_idx));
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
                    S <= ascon_round(S, p8_const(round_idx));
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
                    if (round_idx == 4'd11) begin
                        S <= post_sbox_only(S, p12_const(4'd11));
                        seg_idx <= 3'd0;
                        round_idx <= 4'd0;
                        if (fi_enable &&
                            (fi_core_mode == CORE_SKIP_H)) begin
                            // Emulate a control-flow skip of the H stage.
                            fi_core_fired <= 1'b1;
                            fsm <= ST_ISLOCK_HINV;
                        end else begin
                            fsm <= ST_ISLOCK_H;
                        end
                    end else begin
                        S <= ascon_round(S, p12_const(round_idx));
                        round_idx <= round_idx + 4'd1;
                    end
                end

                ST_ISLOCK_H: begin
                    S <= apply_perm_segment8(S, H_effective, seg_idx);
                    if (fi_enable && !fi_core_fired &&
                        (fi_core_mode == CORE_H_ENTRY_FLIP))
                        fi_core_fired <= 1'b1;
                    if (seg_idx == 3'd7) begin
                        seg_idx <= 3'd0;
                        fsm <= ST_ISLOCK_HINV;
                    end else begin
                        seg_idx <= seg_idx + 3'd1;
                    end
                end

                ST_ISLOCK_HINV: begin
                    if (auth_effective ||
                        (fi_enable && (fi_core_mode == CORE_FORCE_HINV))) begin
                        S <= apply_perm_segment8(S, Hinv_effective, seg_idx);
                    end else begin
                        S <= S;
                    end

                    if (fi_enable && !fi_core_fired &&
                        ((fi_core_mode == CORE_AUTH_FORCE_PASS) ||
                         (fi_core_mode == CORE_AUTH_FORCE_FAIL) ||
                         (fi_core_mode == CORE_FORCE_HINV) ||
                         (fi_core_mode == CORE_HINV_ENTRY_FLIP)))
                        fi_core_fired <= 1'b1;

                    if (seg_idx == 3'd7) begin
                        seg_idx <= 3'd0;
                        fsm <= ST_ISLOCK_PL;
                    end else begin
                        seg_idx <= seg_idx + 3'd1;
                    end
                end

                ST_ISLOCK_PL: begin
                    S <= linear_layer_only(S);
                    fsm <= ST_TAG;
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
