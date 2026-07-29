`timescale 1ns / 1ps
`ifndef ONLINE_F8_TABLE_ENTRIES
`define ONLINE_F8_TABLE_ENTRIES 32
`endif
`ifndef ONLINE_F8_GEN_POINTS
`define ONLINE_F8_GEN_POINTS 5
`endif

/*
 * Small pre-silicon generation/authorization trusted-boundary campaign
 * for the POST-S-BOX online Folded-8 IS-Lock implementation.
 *
 * This is controlled RTL-level logical fault injection.  It is not a
 * physical EM, laser, voltage-glitch, or clock-glitch experiment.
 */
module tb_online_f8_boundary_campaign #(
    parameter integer TABLE_ENTRIES = `ONLINE_F8_TABLE_ENTRIES,
    parameter integer GEN_POINTS    = `ONLINE_F8_GEN_POINTS
);
    localparam integer CLK_PERIOD_NS = 10;
    localparam integer MAX_CYCLES    = 20000;

    localparam integer AUTHORIZED   = 1;
    localparam integer UNAUTHORIZED = 0;

    localparam [3:0] CORE_NONE             = 4'd0;
    localparam [3:0] CORE_AUTH_FORCE_PASS  = 4'd1;
    localparam [3:0] CORE_AUTH_FORCE_FAIL  = 4'd2;
    localparam [3:0] CORE_SKIP_H           = 4'd3;
    localparam [3:0] CORE_FORCE_HINV       = 4'd4;
    localparam [3:0] CORE_H_ENTRY_FLIP     = 4'd5;
    localparam [3:0] CORE_HINV_ENTRY_FLIP  = 4'd6;

    localparam [2:0] GEN_NONE            = 3'd0;
    localparam [2:0] GEN_PREMATURE_DONE  = 3'd1;
    localparam [2:0] GEN_SKIP_SWAP1      = 3'd2;
    localparam [2:0] GEN_SKIP_INV_WRITE  = 3'd3;
    localparam [2:0] GEN_PRG_BITFLIP     = 3'd4;

    localparam integer CAMP_CLEAN             = 0;
    localparam integer CAMP_CORE_BOUNDARY     = 1;
    localparam integer CAMP_TABLE_CORRUPTION  = 2;
    localparam integer CAMP_GENERATOR_CONTROL = 3;
    localparam integer CAMP_GENERATOR_DATA    = 4;

    localparam integer OUT_NO_EFFECT             = 0;
    localparam integer OUT_STANDARD_BYPASS       = 1;
    localparam integer OUT_AUTH_DOWNGRADE        = 2;
    localparam integer OUT_AUTHORIZED_CORRUPTION = 3;
    localparam integer OUT_LOCK_DOMAIN_CHANGED   = 4;
    localparam integer OUT_TIMEOUT               = 5;
    localparam integer OUT_UNKNOWN               = 6;

    localparam [255:0] EXPECTED_CT =
        256'hCB34D04660A66DBFBE9C856601F5B8AA51A499B55AC8F7FBEFBC331A613EE9CD;
    localparam [127:0] EXPECTED_TAG =
        128'hFD191750A47F211C0A15ED28173D7CAA;

    reg clk;
    reg rst_n;
    reg start;
    reg [127:0] key;
    reg [79:0]  lock_key;
    reg [79:0]  hk;
    reg [127:0] nonce;
    reg [255:0] ad;
    reg [255:0] pt;

    reg         fi_enable;
    reg [3:0]   fi_core_mode;
    reg [2:0]   fi_gen_mode;
    reg [5:0]   fi_index;
    reg [5:0]   fi_bit;

    wire ref_done;
    wire [255:0] ref_ct;
    wire [127:0] ref_tag;
    wire ref_hgen_done;
    wire ref_auth_valid;

    wire fi_done;
    wire [255:0] fi_ct;
    wire [127:0] fi_tag;
    wire fi_hgen_done;
    wire fi_auth_valid;
    wire fi_auth_raw;
    wire [159:0] fi_H;
    wire [159:0] fi_Hinv;
    wire [4:0]   fi_fsm;
    wire [3:0]   fi_hgen_state;
    wire fi_core_fired;
    wire fi_gen_fired;

    integer csv_fd;
    integer trial_id;
    integer total_trials;
    integer total_no_effect;
    integer total_standard_bypass;
    integer total_auth_downgrade;
    integer total_auth_corrupt;
    integer total_lock_changed;
    integer total_timeout;
    integer total_unknown;
    integer i;
    integer p;

    reg [255:0] clean_unauth_ct;
    reg [127:0] clean_unauth_tag;
    reg clean_unauth_valid;

    ascon128a_islock_post_online_f8 u_reference (
        .clk(clk), .rst_n(rst_n), .start(start),
        .key(key), .lock_key(lock_key), .hk(hk),
        .nonce(nonce), .ad(ad), .pt(pt),
        .done(ref_done), .ct(ref_ct), .tag(ref_tag),
        .hgen_done(ref_hgen_done), .auth_valid(ref_auth_valid)
    );

    ascon128a_islock_post_online_f8_fi_sim u_faulted (
        .clk(clk), .rst_n(rst_n), .start(start),
        .key(key), .lock_key(lock_key), .hk(hk),
        .nonce(nonce), .ad(ad), .pt(pt),
        .fi_enable(fi_enable),
        .fi_core_mode(fi_core_mode),
        .fi_gen_mode(fi_gen_mode),
        .fi_index(fi_index),
        .fi_bit(fi_bit),
        .done(fi_done), .ct(fi_ct), .tag(fi_tag),
        .hgen_done(fi_hgen_done), .auth_valid(fi_auth_valid),
        .debug_auth_raw(fi_auth_raw),
        .debug_H(fi_H), .debug_Hinv(fi_Hinv),
        .debug_fsm(fi_fsm), .debug_hgen_state(fi_hgen_state),
        .fi_core_fired(fi_core_fired), .fi_gen_fired(fi_gen_fired)
    );

    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD_NS/2) clk = ~clk;
    end

    function automatic integer gen_point_premature(input integer position);
        begin
            case (position)
                0: gen_point_premature = 0;
                1: gen_point_premature = 8;
                2: gen_point_premature = 16;
                3: gen_point_premature = 24;
                default: gen_point_premature = 31;
            endcase
        end
    endfunction

    function automatic integer gen_point_swap(input integer position);
        begin
            case (position)
                0: gen_point_swap = 31;
                1: gen_point_swap = 24;
                2: gen_point_swap = 16;
                3: gen_point_swap = 8;
                default: gen_point_swap = 1;
            endcase
        end
    endfunction

    function automatic integer gen_point_inverse(input integer position);
        begin
            case (position)
                0: gen_point_inverse = 0;
                1: gen_point_inverse = 8;
                2: gen_point_inverse = 16;
                3: gen_point_inverse = 24;
                default: gen_point_inverse = 31;
            endcase
        end
    endfunction

    function automatic integer gen_point_prg_round(input integer position);
        begin
            case (position)
                0: gen_point_prg_round = 1;
                1: gen_point_prg_round = 8;
                2: gen_point_prg_round = 16;
                3: gen_point_prg_round = 24;
                default: gen_point_prg_round = 31;
            endcase
        end
    endfunction

    function automatic integer gen_point_prg_bit(input integer position);
        begin
            case (position)
                0: gen_point_prg_bit = 0;
                1: gen_point_prg_bit = 13;
                2: gen_point_prg_bit = 27;
                3: gen_point_prg_bit = 42;
                default: gen_point_prg_bit = 63;
            endcase
        end
    endfunction

    task automatic check_table_integrity;
        output integer bijective_o;
        output integer inverse_o;
        integer k;
        integer v;
        reg [31:0] seen;
        begin
            seen = 32'd0;
            bijective_o = 1;
            inverse_o = 1;
            for (k = 0; k < 32; k = k + 1) begin
                v = fi_H[k * 5 +: 5];
                if ((v < 0) || (v > 31)) begin
                    bijective_o = 0;
                    inverse_o = 0;
                end else begin
                    if (seen[v])
                        bijective_o = 0;
                    seen[v] = 1'b1;
                    if (fi_Hinv[v * 5 +: 5] !== k[4:0])
                        inverse_o = 0;
                end
            end
            if (seen !== 32'hFFFFFFFF)
                bijective_o = 0;
        end
    endtask

    task automatic run_trial;
        input integer campaign_i;
        input integer auth_i;
        input integer core_mode_i;
        input integer gen_mode_i;
        input integer index_i;
        input integer bit_i;

        integer cycle_count;
        integer ref_done_cycle;
        integer fi_done_cycle;
        integer outcome;
        integer bijective_i;
        integer inverse_i;
        integer ref_is_standard;
        integer fi_is_standard;
        integer fi_matches_ref;
        integer fi_matches_clean_unauth;
        integer core_fired_i;
        integer gen_fired_i;
        begin
            trial_id = trial_id + 1;

            rst_n = 1'b0;
            start = 1'b0;
            hk = (auth_i == AUTHORIZED) ?
                80'h6666AAAAEEEEAAAA6666 :
                80'h6666AAAAEEEEAAAA6600;
            fi_enable = ((core_mode_i != CORE_NONE) ||
                         (gen_mode_i != GEN_NONE));
            fi_core_mode = core_mode_i[3:0];
            fi_gen_mode = gen_mode_i[2:0];
            fi_index = index_i[5:0];
            fi_bit = bit_i[5:0];

            repeat (3) @(posedge clk);
            #1;
            rst_n = 1'b1;
            repeat (2) @(posedge clk);

            @(negedge clk);
            start = 1'b1;
            @(posedge clk);
            #1;
            cycle_count = 1;
            ref_done_cycle = -1;
            fi_done_cycle = -1;
            if (ref_done === 1'b1) ref_done_cycle = cycle_count;
            if (fi_done === 1'b1) fi_done_cycle = cycle_count;
            @(negedge clk);
            start = 1'b0;

            while (((ref_done_cycle < 0) || (fi_done_cycle < 0)) &&
                   (cycle_count < MAX_CYCLES)) begin
                @(posedge clk);
                #1;
                cycle_count = cycle_count + 1;
                if ((ref_done === 1'b1) && (ref_done_cycle < 0))
                    ref_done_cycle = cycle_count;
                if ((fi_done === 1'b1) && (fi_done_cycle < 0))
                    fi_done_cycle = cycle_count;
            end

            if ((ref_done_cycle < 0) || (ref_done_cycle != 547)) begin
                $display("FATAL: reference latency failure trial=%0d latency=%0d", trial_id, ref_done_cycle);
                $fclose(csv_fd);
                $fatal(1);
            end

            ref_is_standard = ((ref_ct === EXPECTED_CT) &&
                               (ref_tag === EXPECTED_TAG)) ? 1 : 0;
            if ((auth_i == AUTHORIZED) && !ref_is_standard) begin
                $display("FATAL: authorized reference output failure trial=%0d", trial_id);
                $fclose(csv_fd);
                $fatal(1);
            end
            if ((auth_i == UNAUTHORIZED) && ref_is_standard) begin
                $display("FATAL: unauthorized reference entered standard Ascon result trial=%0d", trial_id);
                $fclose(csv_fd);
                $fatal(1);
            end

            if ((campaign_i == CAMP_CLEAN) &&
                (auth_i == UNAUTHORIZED)) begin
                clean_unauth_ct = ref_ct;
                clean_unauth_tag = ref_tag;
                clean_unauth_valid = 1'b1;
            end

            if ((auth_i == UNAUTHORIZED) && clean_unauth_valid &&
                ((ref_ct !== clean_unauth_ct) ||
                 (ref_tag !== clean_unauth_tag))) begin
                $display("FATAL: unauthorized reference changed trial=%0d", trial_id);
                $fclose(csv_fd);
                $fatal(1);
            end

            check_table_integrity(bijective_i, inverse_i);
            core_fired_i = (fi_core_fired === 1'b1) ? 1 : 0;
            gen_fired_i = (fi_gen_fired === 1'b1) ? 1 : 0;

            fi_is_standard = ((fi_ct === EXPECTED_CT) &&
                              (fi_tag === EXPECTED_TAG)) ? 1 : 0;
            fi_matches_ref = ((fi_ct === ref_ct) &&
                              (fi_tag === ref_tag)) ? 1 : 0;
            fi_matches_clean_unauth =
                (clean_unauth_valid &&
                 (fi_ct === clean_unauth_ct) &&
                 (fi_tag === clean_unauth_tag)) ? 1 : 0;

            if (fi_done_cycle < 0) begin
                outcome = OUT_TIMEOUT;
            end else if ((^fi_ct === 1'bx) || (^fi_tag === 1'bx) ||
                         (fi_auth_valid !== 1'b0 && fi_auth_valid !== 1'b1)) begin
                outcome = OUT_UNKNOWN;
            end else if (fi_matches_ref) begin
                outcome = OUT_NO_EFFECT;
            end else if ((auth_i == UNAUTHORIZED) && fi_is_standard) begin
                outcome = OUT_STANDARD_BYPASS;
            end else if ((auth_i == AUTHORIZED) && fi_matches_clean_unauth) begin
                outcome = OUT_AUTH_DOWNGRADE;
            end else if (auth_i == AUTHORIZED) begin
                outcome = OUT_AUTHORIZED_CORRUPTION;
            end else begin
                outcome = OUT_LOCK_DOMAIN_CHANGED;
            end

            total_trials = total_trials + 1;
            case (outcome)
                OUT_NO_EFFECT:
                    total_no_effect = total_no_effect + 1;
                OUT_STANDARD_BYPASS:
                    total_standard_bypass = total_standard_bypass + 1;
                OUT_AUTH_DOWNGRADE:
                    total_auth_downgrade = total_auth_downgrade + 1;
                OUT_AUTHORIZED_CORRUPTION:
                    total_auth_corrupt = total_auth_corrupt + 1;
                OUT_LOCK_DOMAIN_CHANGED:
                    total_lock_changed = total_lock_changed + 1;
                OUT_TIMEOUT:
                    total_timeout = total_timeout + 1;
                default:
                    total_unknown = total_unknown + 1;
            endcase

            $fdisplay(csv_fd,
                "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%064h,%032h",
                trial_id,
                campaign_i,
                auth_i,
                core_mode_i,
                gen_mode_i,
                index_i,
                bit_i,
                ref_done_cycle,
                fi_done_cycle,
                core_fired_i,
                gen_fired_i,
                (fi_auth_raw === 1'b1) ? 1 : 0,
                (fi_auth_valid === 1'b1) ? 1 : 0,
                bijective_i,
                inverse_i,
                fi_matches_ref,
                fi_is_standard,
                outcome,
                fi_ct,
                fi_tag
            );
        end
    endtask

    initial begin
        if ((TABLE_ENTRIES < 1) || (TABLE_ENTRIES > 32)) begin
            $display("FATAL: TABLE_ENTRIES must be in [1,32]");
            $fatal(1);
        end
        if ((GEN_POINTS < 1) || (GEN_POINTS > 5)) begin
            $display("FATAL: GEN_POINTS must be in [1,5]");
            $fatal(1);
        end

        rst_n = 1'b0;
        start = 1'b0;
        fi_enable = 1'b0;
        fi_core_mode = CORE_NONE;
        fi_gen_mode = GEN_NONE;
        fi_index = 6'd0;
        fi_bit = 6'd0;

        key      = 128'h000102030405060708090A0B0C0D0E0F;
        lock_key = 80'h6666AAAAEEEEAAAA6666;
        hk       = lock_key;
        nonce    = 128'h101112131415161718191A1B1C1D1E1F;
        pt       = 256'h202122232425262728292A2B2C2D2E2F303132333435363738393A3B3C3D3E3F;
        ad       = 256'h303132333435363738393A3B3C3D3E3F404142434445464748494A4B4C4D4E4F;

        trial_id = 0;
        total_trials = 0;
        total_no_effect = 0;
        total_standard_bypass = 0;
        total_auth_downgrade = 0;
        total_auth_corrupt = 0;
        total_lock_changed = 0;
        total_timeout = 0;
        total_unknown = 0;
        clean_unauth_ct = 256'd0;
        clean_unauth_tag = 128'd0;
        clean_unauth_valid = 1'b0;

        csv_fd = $fopen("online_f8_boundary_results.csv", "w");
        if (csv_fd == 0) begin
            $display("FATAL: cannot open result CSV");
            $fatal(1);
        end
        $fdisplay(csv_fd,
            "trial,campaign,authorized,core_mode,gen_mode,index,bit,ref_latency,fi_latency,core_fired,gen_fired,auth_raw,auth_effective,h_bijective,h_inverse_ok,matches_reference,is_standard,outcome,observed_ct,observed_tag");

        // 1. Clean equivalence on both execution paths.
        run_trial(CAMP_CLEAN, AUTHORIZED, CORE_NONE, GEN_NONE, 0, 0);
        run_trial(CAMP_CLEAN, UNAUTHORIZED, CORE_NONE, GEN_NONE, 0, 0);
        if (!clean_unauth_valid) begin
            $display("FATAL: clean unauthorized reference was not captured");
            $fclose(csv_fd);
            $fatal(1);
        end
        $display("CLEAN_EQUIVALENCE_PASS authorized_latency=547 unauthorized_latency=547");

        // 2. Four direct generation/authorization boundary scenarios.
        run_trial(CAMP_CORE_BOUNDARY, UNAUTHORIZED, CORE_AUTH_FORCE_PASS, GEN_NONE, 0, 0);
        run_trial(CAMP_CORE_BOUNDARY, AUTHORIZED, CORE_AUTH_FORCE_FAIL, GEN_NONE, 0, 0);
        run_trial(CAMP_CORE_BOUNDARY, UNAUTHORIZED, CORE_SKIP_H, GEN_NONE, 0, 0);
        run_trial(CAMP_CORE_BOUNDARY, UNAUTHORIZED, CORE_FORCE_HINV, GEN_NONE, 0, 0);
        $display("Completed direct core-boundary scenarios");

        // 3. Scan one-bit corruption of each H entry on the unauthorized path.
        for (i = 0; i < TABLE_ENTRIES; i = i + 1)
            run_trial(CAMP_TABLE_CORRUPTION, UNAUTHORIZED,
                      CORE_H_ENTRY_FLIP, GEN_NONE, i, 0);
        $display("Completed H-entry corruption scan entries=%0d", TABLE_ENTRIES);

        // 4. Scan one-bit corruption of each Hinv entry on the authorized path.
        for (i = 0; i < TABLE_ENTRIES; i = i + 1)
            run_trial(CAMP_TABLE_CORRUPTION, AUTHORIZED,
                      CORE_HINV_ENTRY_FLIP, GEN_NONE, i, 0);
        $display("Completed Hinv-entry corruption scan entries=%0d", TABLE_ENTRIES);

        // 5. Early generator-complete faults at representative init positions.
        for (p = 0; p < GEN_POINTS; p = p + 1) begin
            run_trial(CAMP_GENERATOR_CONTROL, AUTHORIZED,
                      CORE_NONE, GEN_PREMATURE_DONE,
                      gen_point_premature(p), 0);
            run_trial(CAMP_GENERATOR_CONTROL, UNAUTHORIZED,
                      CORE_NONE, GEN_PREMATURE_DONE,
                      gen_point_premature(p), 0);
        end
        $display("Completed premature-done scenarios points=%0d", GEN_POINTS);

        // 6. Skip the second write of selected Fisher-Yates swaps.
        for (p = 0; p < GEN_POINTS; p = p + 1) begin
            run_trial(CAMP_GENERATOR_CONTROL, AUTHORIZED,
                      CORE_NONE, GEN_SKIP_SWAP1,
                      gen_point_swap(p), 0);
            run_trial(CAMP_GENERATOR_CONTROL, UNAUTHORIZED,
                      CORE_NONE, GEN_SKIP_SWAP1,
                      gen_point_swap(p), 0);
        end
        $display("Completed Fisher-Yates skip scenarios points=%0d", GEN_POINTS);

        // 7. Skip selected inverse-table writes on the authorized path.
        for (p = 0; p < GEN_POINTS; p = p + 1)
            run_trial(CAMP_GENERATOR_CONTROL, AUTHORIZED,
                      CORE_NONE, GEN_SKIP_INV_WRITE,
                      gen_point_inverse(p), 0);
        $display("Completed inverse-write skip scenarios points=%0d", GEN_POINTS);

        // 8. Transient PRG-state corruption.  H/Hinv should remain an
        // internally consistent pair even though the lock-domain mapping changes.
        for (p = 0; p < GEN_POINTS; p = p + 1) begin
            run_trial(CAMP_GENERATOR_DATA, AUTHORIZED,
                      CORE_NONE, GEN_PRG_BITFLIP,
                      gen_point_prg_round(p), gen_point_prg_bit(p));
            run_trial(CAMP_GENERATOR_DATA, UNAUTHORIZED,
                      CORE_NONE, GEN_PRG_BITFLIP,
                      gen_point_prg_round(p), gen_point_prg_bit(p));
        end
        $display("Completed PRG-state bit-flip scenarios points=%0d", GEN_POINTS);

        $fclose(csv_fd);

        $display("============================================================");
        $display("ONLINE F8 GENERATION/AUTHORIZATION BOUNDARY CAMPAIGN COMPLETE");
        $display("TABLE_ENTRIES          : %0d", TABLE_ENTRIES);
        $display("GEN_POINTS             : %0d", GEN_POINTS);
        $display("Total trials           : %0d", total_trials);
        $display("No effect              : %0d", total_no_effect);
        $display("Standard-domain bypass : %0d", total_standard_bypass);
        $display("Authorization downgrade: %0d", total_auth_downgrade);
        $display("Authorized corruption  : %0d", total_auth_corrupt);
        $display("Lock-domain changed    : %0d", total_lock_changed);
        $display("Timeout                : %0d", total_timeout);
        $display("Unknown/X              : %0d", total_unknown);
        $display("CSV                     : online_f8_boundary_results.csv");
        $display("============================================================");
        $finish;
    end
endmodule
