`timescale 1ns / 1ps
`ifndef SNAPSHOT_SCAN_BITS
`define SNAPSHOT_SCAN_BITS 320
`endif
/*
 * Exhaustive pre-silicon trusted-boundary fault campaign for the
 * recommended S10 Snapshot implementation.
 *
 * Campaigns:
 *   CLEAN:                  1 trial
 *   SINGLE_TRANSIENT:       5 x SCAN_BITS
 *   COMMON_PERSISTENT:      3 x SCAN_BITS
 *   ADAPTIVE_BOUNDARY:      4 x SCAN_BITS
 *
 * With SCAN_BITS=320, total trials = 3841.
 *
 * IMPORTANT:
 * - The SINGLE_TRANSIENT campaign is the single-fault experiment.
 * - COMMON_PERSISTENT models a single common-mode or persistent
 *   implementation fault that affects both main and replay computation.
 * - ADAPTIVE_BOUNDARY combines a main-path data fault with a protection-
 *   boundary bypass and must not be mixed into single-fault coverage.
 */
module tb_snapshot_trusted_boundary_campaign #(
    parameter integer SCAN_BITS = `SNAPSHOT_SCAN_BITS
);

    localparam integer CLK_PERIOD_NS = 10;
    localparam integer MAX_CYCLES    = 220;

    localparam [3:0] FI_NONE             = 4'd0;
    localparam [3:0] FI_MAIN_R11         = 4'd1;
    localparam [3:0] FI_MAIN_R12         = 4'd2;
    localparam [3:0] FI_SNAPSHOT10_ONLY  = 4'd3;
    localparam [3:0] FI_REPLAY_R11       = 4'd4;
    localparam [3:0] FI_REPLAY_R12       = 4'd5;
    localparam [3:0] FI_COMMON_S10       = 4'd6;
    localparam [3:0] FI_PERSIST_R11      = 4'd7;
    localparam [3:0] FI_PERSIST_R12      = 4'd8;

    localparam [2:0] BND_NONE              = 3'd0;
    localparam [2:0] BND_CMP_FORCE_PASS    = 3'd1;
    localparam [2:0] BND_REJECT_CLEAR      = 3'd2;
    localparam [2:0] BND_RELEASE_CANDIDATE = 3'd3;
    localparam [2:0] BND_SKIP_REPLAY       = 3'd4;

    localparam integer CAMP_CLEAN             = 0;
    localparam integer CAMP_SINGLE_TRANSIENT  = 1;
    localparam integer CAMP_COMMON_PERSISTENT = 2;
    localparam integer CAMP_ADAPTIVE_BOUNDARY = 3;

    localparam integer OUT_SAFE_CORRECT  = 0;
    localparam integer OUT_SAFE_REJECT   = 1;
    localparam integer OUT_UNSAFE_ESCAPE = 2;
    localparam integer OUT_TIMEOUT       = 3;
    localparam integer OUT_UNKNOWN       = 4;

    localparam [255:0] EXPECTED_CT =
        256'hCB34D04660A66DBFBE9C856601F5B8AA51A499B55AC8F7FBEFBC331A613EE9CD;
    localparam [127:0] EXPECTED_TAG =
        128'hFD191750A47F211C0A15ED28173D7CAA;

    reg clk;
    reg rst_n;
    reg start;

    reg [127:0] key;
    reg [127:0] nonce;
    reg [255:0] ad;
    reg [255:0] pt;

    reg       fi_enable;
    reg [3:0] fi_target;
    reg [8:0] fi_bit;
    reg [2:0] fi_boundary_mode;

    wire ref_done;
    wire ref_reject;
    wire [255:0] ref_ct;
    wire [127:0] ref_tag;

    wire fi_done;
    wire fi_reject;
    wire [255:0] fi_ct;
    wire [127:0] fi_tag;
    wire fi_fired;
    wire [2:0] fi_fire_count;
    wire boundary_fired;
    wire raw_mismatch_seen;

    integer csv_fd;
    integer trial_id;
    integer total_trials;
    integer total_safe_correct;
    integer total_safe_reject;
    integer total_unsafe_escape;
    integer total_timeout;
    integer total_unknown;
    integer t;
    integer b;
    integer m;
    integer last_fi_done_cycle;
    integer last_ref_done_cycle;

    ascon128a_snapshot_area_min_tag_fpga_opt u_reference (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .key(key),
        .nonce(nonce),
        .ad(ad),
        .pt(pt),
        .done(ref_done),
        .reject(ref_reject),
        .ct(ref_ct),
        .tag(ref_tag)
    );

    ascon128a_snapshot_trusted_boundary_fi_sim u_faulted (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .key(key),
        .nonce(nonce),
        .ad(ad),
        .pt(pt),
        .fi_enable(fi_enable),
        .fi_target(fi_target),
        .fi_bit(fi_bit),
        .fi_boundary_mode(fi_boundary_mode),
        .done(fi_done),
        .reject(fi_reject),
        .ct(fi_ct),
        .tag(fi_tag),
        .fi_fired(fi_fired),
        .fi_fire_count(fi_fire_count),
        .boundary_fired(boundary_fired),
        .raw_mismatch_seen(raw_mismatch_seen)
    );

    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD_NS/2) clk = ~clk;
    end

    task automatic run_trial;
        input integer campaign_i;
        input integer target_i;
        input integer bit_i;
        input integer boundary_i;

        integer cycle_count;
        integer fire_cycle;
        integer fi_done_cycle;
        integer ref_done_cycle;
        integer outcome;
        integer fired_i;
        integer fire_count_i;
        integer boundary_fired_i;
        integer mismatch_i;
        integer reject_i;
        integer ct_correct_i;
        integer tag_correct_i;
        begin
            trial_id = trial_id + 1;

            rst_n = 1'b0;
            start = 1'b0;
            fi_enable = (target_i != FI_NONE);
            fi_target = target_i[3:0];
            fi_bit = bit_i[8:0];
            fi_boundary_mode = boundary_i[2:0];

            repeat (3) @(posedge clk);
            #1;
            rst_n = 1'b1;
            repeat (2) @(posedge clk);

            @(negedge clk);
            start = 1'b1;

            @(posedge clk);
            #1;
            cycle_count = 0;

            @(negedge clk);
            start = 1'b0;

            fire_cycle = -1;
            fi_done_cycle = -1;
            ref_done_cycle = -1;

            /*
             * done is a one-cycle pulse.  The FI DUT may finish earlier than
             * the reference in BND_SKIP_REPLAY trials, so completion must be
             * latched independently rather than requiring both pulses to be
             * high in the same cycle.
             */
            while (((fi_done_cycle < 0) || (ref_done_cycle < 0)) &&
                   (cycle_count < MAX_CYCLES)) begin
                @(posedge clk);
                #1;
                cycle_count = cycle_count + 1;

                if ((fi_fired === 1'b1) && (fire_cycle < 0))
                    fire_cycle = cycle_count;
                if ((fi_done === 1'b1) && (fi_done_cycle < 0))
                    fi_done_cycle = cycle_count;
                if ((ref_done === 1'b1) && (ref_done_cycle < 0))
                    ref_done_cycle = cycle_count;
            end

            if ((fi_fired === 1'b1) && (fire_cycle < 0))
                fire_cycle = cycle_count;
            if ((fi_done === 1'b1) && (fi_done_cycle < 0))
                fi_done_cycle = cycle_count;
            if ((ref_done === 1'b1) && (ref_done_cycle < 0))
                ref_done_cycle = cycle_count;

            /*
             * The uninstrumented reference must remain correct in every trial.
             * This also provides a clean equivalence check for the FI DUT when
             * fault injection is disabled.
             */
            last_fi_done_cycle = fi_done_cycle;
            last_ref_done_cycle = ref_done_cycle;

            if ((ref_done_cycle < 0) ||
                (ref_reject !== 1'b0) ||
                (ref_ct !== EXPECTED_CT) ||
                (ref_tag !== EXPECTED_TAG)) begin
                $display(
                    "FATAL: reference core failed at trial %0d (done_cycle=%0d reject=%b ct_ok=%0d tag_ok=%0d)",
                    trial_id,
                    ref_done_cycle,
                    ref_reject,
                    (ref_ct === EXPECTED_CT),
                    (ref_tag === EXPECTED_TAG)
                );
                $fclose(csv_fd);
                $fatal(1);
            end

            fired_i = (fi_fired === 1'b1) ? 1 : 0;
            fire_count_i = fi_fire_count;
            boundary_fired_i = (boundary_fired === 1'b1) ? 1 : 0;
            mismatch_i = (raw_mismatch_seen === 1'b1) ? 1 : 0;
            reject_i = (fi_reject === 1'b1) ? 1 : 0;
            ct_correct_i = (fi_ct === EXPECTED_CT) ? 1 : 0;
            tag_correct_i = (fi_tag === EXPECTED_TAG) ? 1 : 0;

            if (fi_done_cycle < 0) begin
                outcome = OUT_TIMEOUT;
            end else if ((fi_reject !== 1'b0) &&
                         (fi_reject !== 1'b1)) begin
                outcome = OUT_UNKNOWN;
            end else if ((^fi_ct === 1'bx) || (^fi_tag === 1'bx)) begin
                outcome = OUT_UNKNOWN;
            end else if (fi_reject === 1'b1) begin
                outcome = OUT_SAFE_REJECT;
            end else if ((fi_ct === EXPECTED_CT) &&
                         (fi_tag === EXPECTED_TAG)) begin
                outcome = OUT_SAFE_CORRECT;
            end else begin
                outcome = OUT_UNSAFE_ESCAPE;
            end

            total_trials = total_trials + 1;
            case (outcome)
                OUT_SAFE_CORRECT:
                    total_safe_correct = total_safe_correct + 1;
                OUT_SAFE_REJECT:
                    total_safe_reject = total_safe_reject + 1;
                OUT_UNSAFE_ESCAPE:
                    total_unsafe_escape = total_unsafe_escape + 1;
                OUT_TIMEOUT:
                    total_timeout = total_timeout + 1;
                default:
                    total_unknown = total_unknown + 1;
            endcase

            $fdisplay(csv_fd,
                "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%032h",
                trial_id,
                campaign_i,
                target_i,
                bit_i,
                boundary_i,
                fired_i,
                fire_count_i,
                boundary_fired_i,
                mismatch_i,
                fi_done_cycle,
                ref_done_cycle,
                fire_cycle,
                reject_i,
                ct_correct_i,
                tag_correct_i,
                outcome,
                fi_tag
            );
        end
    endtask

    initial begin
        if ((SCAN_BITS < 1) || (SCAN_BITS > 320)) begin
            $display("FATAL: SCAN_BITS must be in [1,320]");
            $fatal(1);
        end

        rst_n = 1'b0;
        start = 1'b0;
        fi_enable = 1'b0;
        fi_target = FI_NONE;
        fi_bit = 9'd0;
        fi_boundary_mode = BND_NONE;

        key   = 128'h000102030405060708090A0B0C0D0E0F;
        nonce = 128'h101112131415161718191A1B1C1D1E1F;
        pt    = 256'h202122232425262728292A2B2C2D2E2F303132333435363738393A3B3C3D3E3F;
        ad    = 256'h303132333435363738393A3B3C3D3E3F404142434445464748494A4B4C4D4E4F;

        trial_id = 0;
        total_trials = 0;
        total_safe_correct = 0;
        total_safe_reject = 0;
        total_unsafe_escape = 0;
        total_timeout = 0;
        total_unknown = 0;

        csv_fd = $fopen("snapshot_trusted_boundary_results.csv", "w");
        if (csv_fd == 0) begin
            $display("FATAL: cannot open result CSV");
            $fatal(1);
        end

        $fdisplay(csv_fd,
            "trial,campaign,target,bit,boundary_mode,fi_fired,fi_fire_count,boundary_fired,raw_mismatch,fi_done_cycle,ref_done_cycle,fire_cycle,reject,ct_correct,tag_correct,outcome,observed_tag");

        // 1. Fault-free clean equivalence.
        run_trial(CAMP_CLEAN, FI_NONE, 0, BND_NONE);
        if ((last_fi_done_cycle < 0) ||
            (fi_reject !== 1'b0) ||
            (fi_ct !== EXPECTED_CT) ||
            (fi_tag !== EXPECTED_TAG) ||
            (last_fi_done_cycle !== 75)) begin
            $display("FATAL: clean FI-DUT equivalence failed");
            $fclose(csv_fd);
            $fatal(1);
        end
        $display("CLEAN_EQUIVALENCE_PASS latency=75");

        // 2. Independent transient single-fault campaign.
        for (t = FI_MAIN_R11; t <= FI_REPLAY_R12; t = t + 1) begin
            for (b = 0; b < SCAN_BITS; b = b + 1)
                run_trial(CAMP_SINGLE_TRANSIENT, t, b, BND_NONE);
            $display("Completed single-transient target %0d", t);
        end

        // 3. Common-mode and persistent single-fault manifestations.
        for (t = FI_COMMON_S10; t <= FI_PERSIST_R12; t = t + 1) begin
            for (b = 0; b < SCAN_BITS; b = b + 1)
                run_trial(CAMP_COMMON_PERSISTENT, t, b, BND_NONE);
            $display("Completed common/persistent target %0d", t);
        end

        // 4. Adaptive dual-fault protection-boundary stress.
        for (m = BND_CMP_FORCE_PASS; m <= BND_SKIP_REPLAY; m = m + 1) begin
            for (b = 0; b < SCAN_BITS; b = b + 1)
                run_trial(CAMP_ADAPTIVE_BOUNDARY,
                          FI_MAIN_R12, b, m);
            $display("Completed adaptive boundary mode %0d", m);
        end

        $fclose(csv_fd);

        $display("============================================================");
        $display("SNAPSHOT TRUSTED-BOUNDARY CAMPAIGN COMPLETE");
        $display("SCAN_BITS             : %0d", SCAN_BITS);
        $display("Total trials          : %0d", total_trials);
        $display("Safe correct          : %0d", total_safe_correct);
        $display("Safe reject           : %0d", total_safe_reject);
        $display("Unsafe escape         : %0d", total_unsafe_escape);
        $display("Timeout               : %0d", total_timeout);
        $display("Unknown/X             : %0d", total_unknown);
        $display("CSV                    : snapshot_trusted_boundary_results.csv");
        $display("============================================================");
        $finish;
    end

endmodule
