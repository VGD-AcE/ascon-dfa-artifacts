`timescale 1ns / 1ps
/*
 * Yosys-compatible helper module for the single
 * POST-S-BOX online Folded-8 IS-Lock configuration.
 *
 * SystemVerilog package/import constructs were removed because the
 * bundled ORFS Yosys image has no Slang plugin and its native frontend
 * rejects module-scope package import. The synthesizable logic is unchanged:
 * PRESENT-80 PRG, rejection sampling, Fisher-Yates shuffle, and H^-1 build.
 */

module islock_present_hgen_fi_sim (
    input  wire         clk,
    input  wire         rst_n,
    input  wire         start,

    input  wire [79:0]  lock_key,
    input  wire [127:0] nonce,
    input  wire [63:0]  domain_const,

    // Simulation-only generator fault controls.
    input  wire         fi_enable,
    input  wire [2:0]   fi_mode,
    input  wire [5:0]   fi_index,
    input  wire [5:0]   fi_bit,

    output reg          done,
    output reg  [159:0] H,
    output reg  [159:0] Hinv,
    output reg          fi_fired,
    output wire [3:0]   debug_state
);

    function automatic [3:0] present_sbox4(input [3:0] x);
        begin
            case (x)
                4'h0: present_sbox4 = 4'hC;
                4'h1: present_sbox4 = 4'h5;
                4'h2: present_sbox4 = 4'h6;
                4'h3: present_sbox4 = 4'hB;
                4'h4: present_sbox4 = 4'h9;
                4'h5: present_sbox4 = 4'h0;
                4'h6: present_sbox4 = 4'hA;
                4'h7: present_sbox4 = 4'hD;
                4'h8: present_sbox4 = 4'h3;
                4'h9: present_sbox4 = 4'hE;
                4'hA: present_sbox4 = 4'hF;
                4'hB: present_sbox4 = 4'h8;
                4'hC: present_sbox4 = 4'h4;
                4'hD: present_sbox4 = 4'h7;
                4'hE: present_sbox4 = 4'h1;
                default: present_sbox4 = 4'h2;
            endcase
        end
    endfunction

    function automatic [63:0] present_sbox64(input [63:0] x);
        integer i;
        begin
            for (i = 0; i < 16; i = i + 1) begin
                present_sbox64[i * 4 +: 4] = present_sbox4(x[i * 4 +: 4]);
            end
        end
    endfunction

    function automatic [63:0] present_p_layer(input [63:0] x);
        integer i;
        integer pos;
        reg [63:0] y;
        begin
            y = 64'd0;
            for (i = 0; i < 63; i = i + 1) begin
                pos = (16 * i) % 63;
                y[pos] = x[i];
            end
            y[63] = x[63];
            present_p_layer = y;
        end
    endfunction

    function automatic [79:0] present_key_update(input [79:0] key, input [4:0] round_counter);
        reg [79:0] k;
        begin
            k = {key[18:0], key[79:19]};
            k[79:76] = present_sbox4(k[79:76]);
            k[19:15] = k[19:15] ^ round_counter;
            present_key_update = k;
        end
    endfunction

    function automatic [3:0] bits_needed(input [5:0] max_i);
        begin
            if (max_i <= 6'd1)
                bits_needed = 4'd1;
            else if (max_i <= 6'd3)
                bits_needed = 4'd2;
            else if (max_i <= 6'd7)
                bits_needed = 4'd3;
            else if (max_i <= 6'd15)
                bits_needed = 4'd4;
            else
                bits_needed = 4'd5;
        end
    endfunction

    function automatic [4:0] take_bits(input [63:0] block, input [6:0] bit_pos, input [3:0] k);
        reg [63:0] shifted;
        begin
            shifted = block >> (64 - bit_pos - k);
            take_bits = shifted[4:0] & ((5'd1 << k) - 5'd1);
        end
    endfunction

    // Simulation-only generator fault modes.
    localparam [2:0] GEN_NONE            = 3'd0;
    localparam [2:0] GEN_PREMATURE_DONE  = 3'd1;
    localparam [2:0] GEN_SKIP_SWAP1      = 3'd2;
    localparam [2:0] GEN_SKIP_INV_WRITE  = 3'd3;
    localparam [2:0] GEN_PRG_BITFLIP     = 3'd4;

    localparam G_IDLE       = 4'd0;
    localparam G_INIT       = 4'd1;
    localparam G_NEED_BLOCK = 4'd2;
    localparam G_PRESENT    = 4'd3;
    localparam G_NEED_BITS  = 4'd4;
    localparam G_TAKE       = 4'd5;
    localparam G_CHECK      = 4'd6;
    localparam G_SWAP0      = 4'd7;
    localparam G_SWAP1      = 4'd8;
    localparam G_INV0       = 4'd9;
    localparam G_INV1       = 4'd10;
    localparam G_DONE       = 4'd11;

    reg [3:0]  state;
    reg [5:0]  init_idx;
    reg [5:0]  inv_idx;
    reg [5:0]  shuffle_i;
    reg [4:0]  r_candidate;
    reg [4:0]  tmp_entry;
    reg [4:0]  h_entry;
    reg [3:0]  k_cur;

    reg [63:0] rand_block;
    reg [6:0]  bit_pos;
    reg [31:0] prg_counter;

    reg [63:0] pr_state;
    reg [79:0] pr_key;
    reg [5:0]  pr_round;

    assign debug_state = state;

    function automatic [63:0] make_mask64(input [5:0] bit_index);
        reg [63:0] mask;
        begin
            mask = 64'd0;
            // bit_index is 6 bits wide and therefore always lies in 0..63.
            mask[bit_index] = 1'b1;
            make_mask64 = mask;
        end
    endfunction

    wire [79:0] key80_base = lock_key;
    wire [63:0] seed_block =
        nonce[127:64] ^ nonce[63:0] ^ domain_const ^ {24'd0, 8'd12, prg_counter};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= G_IDLE;
            done        <= 1'b0;
            H           <= 160'd0;
            Hinv        <= 160'd0;
            init_idx    <= 6'd0;
            inv_idx     <= 6'd0;
            shuffle_i   <= 6'd31;
            r_candidate <= 5'd0;
            tmp_entry   <= 5'd0;
            h_entry     <= 5'd0;
            k_cur       <= 4'd0;
            rand_block  <= 64'd0;
            bit_pos     <= 7'd64;
            prg_counter <= 32'd0;
            pr_state    <= 64'd0;
            pr_key      <= 80'd0;
            pr_round    <= 6'd0;
            fi_fired    <= 1'b0;
        end else begin
            case (state)
                G_IDLE: begin
                    done <= 1'b0;
                    if (start) begin
                        fi_fired <= 1'b0;
                        H <= 160'd0;
                        Hinv <= 160'd0;
                        init_idx <= 6'd0;
                        inv_idx <= 6'd0;
                        shuffle_i <= 6'd31;
                        bit_pos <= 7'd64;
                        prg_counter <= 32'd0;
                        state <= G_INIT;
                    end
                end

                G_INIT: begin
                    if (fi_enable && !fi_fired &&
                        (fi_mode == GEN_PREMATURE_DONE) &&
                        (init_idx == fi_index)) begin
                        // Emulate an early generator-complete/control-flow fault.
                        // The current and remaining H entries and all Hinv entries
                        // retain their reset values.
                        fi_fired <= 1'b1;
                        state <= G_DONE;
                    end else begin
                        H[init_idx * 5 +: 5] <= init_idx[4:0];
                        if (init_idx == 6'd31) begin
                            state <= G_NEED_BITS;
                        end else begin
                            init_idx <= init_idx + 6'd1;
                        end
                    end
                end

                G_NEED_BITS: begin
                    if (shuffle_i == 6'd0) begin
                        inv_idx <= 6'd0;
                        state <= G_INV0;
                    end else begin
                        k_cur <= bits_needed(shuffle_i);
                        if ((bit_pos + bits_needed(shuffle_i)) > 7'd64) begin
                            state <= G_NEED_BLOCK;
                        end else begin
                            state <= G_TAKE;
                        end
                    end
                end

                G_NEED_BLOCK: begin
                    pr_state <= seed_block;
                    pr_key <= key80_base;
                    pr_round <= 6'd1;
                    state <= G_PRESENT;
                end

                G_PRESENT: begin
                    if (pr_round <= 6'd31) begin
                        if (fi_enable && !fi_fired &&
                            (fi_mode == GEN_PRG_BITFLIP) &&
                            (pr_round == fi_index)) begin
                            pr_state <=
                                present_p_layer(present_sbox64(pr_state ^ pr_key[79:16])) ^
                                make_mask64(fi_bit);
                            fi_fired <= 1'b1;
                        end else begin
                            pr_state <= present_p_layer(present_sbox64(pr_state ^ pr_key[79:16]));
                        end
                        pr_key <= present_key_update(pr_key, pr_round[4:0]);
                        pr_round <= pr_round + 6'd1;
                    end else begin
                        rand_block <= pr_state ^ pr_key[79:16];
                        bit_pos <= 7'd0;
                        prg_counter <= prg_counter + 32'd1;
                        state <= G_NEED_BITS;
                    end
                end

                G_TAKE: begin
                    r_candidate <= take_bits(rand_block, bit_pos, k_cur);
                    bit_pos <= bit_pos + k_cur;
                    state <= G_CHECK;
                end

                G_CHECK: begin
                    if ({1'b0, r_candidate} <= shuffle_i) begin
                        state <= G_SWAP0;
                    end else begin
                        state <= G_NEED_BITS;
                    end
                end

                G_SWAP0: begin
                    tmp_entry <= H[shuffle_i * 5 +: 5];
                    H[shuffle_i * 5 +: 5] <= H[r_candidate * 5 +: 5];
                    state <= G_SWAP1;
                end

                G_SWAP1: begin
                    if (fi_enable && !fi_fired &&
                        (fi_mode == GEN_SKIP_SWAP1) &&
                        (shuffle_i == fi_index)) begin
                        // Skip the second Fisher-Yates swap write.  This leaves
                        // a duplicated table value and removes another value.
                        fi_fired <= 1'b1;
                    end else begin
                        H[r_candidate * 5 +: 5] <= tmp_entry;
                    end
                    shuffle_i <= shuffle_i - 6'd1;
                    state <= G_NEED_BITS;
                end

                G_INV0: begin
                    h_entry <= H[inv_idx * 5 +: 5];
                    state <= G_INV1;
                end

                G_INV1: begin
                    if (fi_enable && !fi_fired &&
                        (fi_mode == GEN_SKIP_INV_WRITE) &&
                        (inv_idx == fi_index)) begin
                        // Skip one inverse-table write.
                        fi_fired <= 1'b1;
                    end else begin
                        Hinv[h_entry * 5 +: 5] <= inv_idx[4:0];
                    end
                    if (inv_idx == 6'd31) begin
                        state <= G_DONE;
                    end else begin
                        inv_idx <= inv_idx + 6'd1;
                        state <= G_INV0;
                    end
                end

                G_DONE: begin
                    done <= 1'b1;
                    if (!start) begin
                        state <= G_IDLE;
                    end
                end

                default: begin
                    state <= G_IDLE;
                end
            endcase
        end
    end

endmodule
