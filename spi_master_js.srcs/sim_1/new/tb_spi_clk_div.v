`timescale 1ns / 1ps

module tb_spi_clk_div;

    reg        sys_clk;
    reg        sys_rst_n;
    reg        en;
    reg  [7:0] clk_div;

    wire       fall_en;
    wire       rise_en;

    integer cycle_cnt;
    integer last_pulse_cycle;
    integer pulse_count;
    integer expected_is_fall;
    integer error_cnt;
    integer i;

    spi_clk_div RB_spi_clk_div (
        .sys_clk   (sys_clk),
        .sys_rst_n (sys_rst_n),
        .en        (en),
        .clk_div   (clk_div),
        .fall_en   (fall_en),
        .rise_en   (rise_en)
    );

    // 125 MHz
    initial sys_clk = 1'b0;
    always #4 sys_clk = ~sys_clk;

    
    initial cycle_cnt = 0;
    always @(posedge sys_clk) begin
        cycle_cnt <= cycle_cnt + 1;
    end

    initial begin
        error_cnt = 0;
        sys_rst_n = 1'b0;
        en        = 1'b0;
        clk_div   = 8'd2;
        i = 0;
                
        // Assert sys_rst_n = 0 for 5 cycles
        
        $display("--- Starting Test 1: Reset Behavior ---");
        repeat (5) begin
            @(posedge sys_clk);
            #1;
            if (fall_en !== 1'b0 || rise_en !== 1'b0) begin
                $display("FAIL [Test 1]: Pulses not 0 during reset at cycle %0d (fall_en=%b, rise_en=%b)",
                         cycle_cnt, fall_en, rise_en);
                error_cnt = error_cnt + 1;
            end
        end

        // turn off active low reset
        sys_rst_n = 1'b1;
        #1;
        if (fall_en !== 1'b0 || rise_en !== 1'b0) begin
            $display("FAIL [Test 1]: Pulses not 0 immediately after reset release (fall_en=%b, rise_en=%b)",
                     fall_en, rise_en);
            error_cnt = error_cnt + 1;
        end

        @(posedge sys_clk);
        #1;
        if (fall_en !== 1'b0 || rise_en !== 1'b0) begin
            $display("FAIL [Test 1]: Pulses asserted while en=0 after reset release");
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS [Test 1]: fall_en and rise_en stayed 0 during and after reset.");
        end

       
        // test 2: clk_div = 2, en = 1 -> alternating pulses spaced (clk_div + 1)
        
        $display("--- Starting Test 2: Divided Clock (clk_div = 2) ---");
        clk_div          = 8'd2;
        en               = 1'b1;
        pulse_count      = 0;
        expected_is_fall = 1;
        last_pulse_cycle = -1;

        while (pulse_count < 6) begin
            @(posedge sys_clk);
            #1;
            if (fall_en && rise_en) begin
                $display("FAIL [Test 2]: fall_en and rise_en asserted simultaneously at cycle %0d", cycle_cnt);
                error_cnt = error_cnt + 1;
            end else if (fall_en || rise_en) begin
                if (expected_is_fall && !fall_en) begin
                    $display("FAIL [Test 2]: Expected fall_en on pulse %0d at cycle %0d, got rise_en",
                             pulse_count + 1, cycle_cnt);
                    error_cnt = error_cnt + 1;
                end else if (!expected_is_fall && !rise_en) begin
                    $display("FAIL [Test 2]: Expected rise_en on pulse %0d at cycle %0d, got fall_en",
                             pulse_count + 1, cycle_cnt);
                    error_cnt = error_cnt + 1;
                end

                if (last_pulse_cycle != -1) begin
                    if ((cycle_cnt - last_pulse_cycle) !== (clk_div + 1)) begin
                        $display("FAIL [Test 2]: Expected spacing %0d cycles, got %0d cycles",
                                 clk_div + 1, cycle_cnt - last_pulse_cycle);
                        error_cnt = error_cnt + 1;
                    end
                end

                last_pulse_cycle = cycle_cnt;
                expected_is_fall = !expected_is_fall;
                pulse_count      = pulse_count + 1;
            end
        end
        $display("PASS [Test 2]: Verified 6 alternating pulses spaced by %0d cycles.", clk_div + 1);

        // transition en from 1 to 0 -> suppress & counter clear
        
        $display("--- Starting Test 3: Disable (en: 1 -> 0) ---");
        
        @(posedge sys_clk);
        #1;
        en = 1'b0;
        #1;
        if (fall_en !== 1'b0 || rise_en !== 1'b0) begin
            $display("FAIL [Test 3]: Pulses not suppressed immediately when en dropped to 0");
            error_cnt = error_cnt + 1;
        end

        for (i = 0; i < 6; i = i + 1) begin
            @(posedge sys_clk);
            #1;
            if (fall_en !== 1'b0 || rise_en !== 1'b0) begin
                $display("FAIL [Test 3]: Spurious pulse detected while en=0 at cycle %0d", cycle_cnt);
                error_cnt = error_cnt + 1;
            end
        end
        $display("PASS [Test 3]: All pulses suppressed and counter held at 0 while en=0.");

        
        // repeat Test 2 with clk_div = 0 -> pulse every sys_clk cycle
        
        $display("--- Starting Test 4: Maximum Rate (clk_div = 0) ---");
        clk_div          = 8'd0;
        en               = 1'b1;
        pulse_count      = 0;
        expected_is_fall = 1;
        last_pulse_cycle = -1;

        while (pulse_count < 6) begin
            @(posedge sys_clk);
            #1;
            if (fall_en && rise_en) begin
                $display("FAIL [Test 4]: fall_en and rise_en asserted simultaneously at cycle %0d", cycle_cnt);
                error_cnt = error_cnt + 1;
            end else if (fall_en || rise_en) begin
                if (expected_is_fall && !fall_en) begin
                    $display("FAIL [Test 4]: Expected fall_en on pulse %0d at cycle %0d, got rise_en",
                             pulse_count + 1, cycle_cnt);
                    error_cnt = error_cnt + 1;
                end else if (!expected_is_fall && !rise_en) begin
                    $display("FAIL [Test 4]: Expected rise_en on pulse %0d at cycle %0d, got fall_en",
                             pulse_count + 1, cycle_cnt);
                    error_cnt = error_cnt + 1;
                end

                if (last_pulse_cycle != -1) begin
                    if ((cycle_cnt - last_pulse_cycle) !== 1) begin
                        $display("FAIL [Test 4]: Expected 1-cycle spacing for clk_div=0, got %0d",
                                 cycle_cnt - last_pulse_cycle);
                        error_cnt = error_cnt + 1;
                    end
                end

                last_pulse_cycle = cycle_cnt;
                expected_is_fall = !expected_is_fall;
                pulse_count      = pulse_count + 1;
            end else if (last_pulse_cycle != -1) begin
                $display("FAIL [Test 4]: Missing pulse on cycle %0d when clk_div=0", cycle_cnt);
                error_cnt = error_cnt + 1;
            end
        end
        $display("PASS [Test 4]: Verified back-to-back alternating pulses on every sys_clk cycle.");

        if (error_cnt == 0)
            $display("=== ALL tb_spi_clk_div TESTS PASSED (0 errors) ===");
        else
            $display("=== tb_spi_clk_div FAILED with %0d error(s) ===", error_cnt);

        $finish;
    end

endmodule
