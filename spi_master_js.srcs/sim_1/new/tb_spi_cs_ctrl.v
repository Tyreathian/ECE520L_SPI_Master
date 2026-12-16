`timescale 1ns / 1ps

module tb_spi_cs_ctrl;

    reg  sys_clk;
    reg  sys_rst_n;
    reg  assert_cs;
    reg  deassert_cs;

    wire cs_n;

    integer i;
    integer error_cnt;

    spi_cs_ctrl RB_spi_cs_ctrl (
        .sys_clk     (sys_clk),
        .sys_rst_n   (sys_rst_n),
        .assert_cs   (assert_cs),
        .deassert_cs (deassert_cs),
        .cs_n        (cs_n)
    );

    // 125 MHz
    initial sys_clk = 1'b0;
    always #4 sys_clk = ~sys_clk;

    initial begin
        error_cnt   = 0;
        sys_rst_n   = 1'b0;
        assert_cs   = 1'b0;
        deassert_cs = 1'b0;
        i = 0;

        // Test 1: Assert reset for 5 clock cycles & cs_n = 1
        
        $display("--- Starting Test 1: Reset Behavior ---");
        repeat (5) @(posedge sys_clk);
        #1;
        sys_rst_n = 1'b1;

        @(posedge sys_clk);
        #1;
        if (cs_n !== 1'b1) begin
            $display("FAIL [Test 1]: Expected cs_n=1 after reset release, got cs_n=%b", cs_n);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS [Test 1]: cs_n=1 verified after reset release.");
        end

        // Test 2: Pulse assert_cs for 1 cycle -> cs_n = 0
        
        $display("--- Starting Test 2: Assert Chip Select ---");
        @(negedge sys_clk);
        assert_cs = 1'b1;
        @(posedge sys_clk);
        #1;
        assert_cs = 1'b0;

        if (cs_n !== 1'b0) begin
            $display("FAIL [Test 2]: Expected cs_n=0 immediately after assert_cs pulse, got cs_n=%b", cs_n);
            error_cnt = error_cnt + 1;
        end

        for (i = 0; i < 5; i = i + 1) begin
            @(posedge sys_clk);
            #1;
            if (cs_n !== 1'b0) begin
                $display("FAIL [Test 2]: cs_n failed to hold low on hold cycle %0d (cs_n=%b)", i + 1, cs_n);
                error_cnt = error_cnt + 1;
            end
        end

        if (error_cnt == 0)
            $display("PASS [Test 2]: cs_n asserted low and held low across multiple cycles.");

        // Test 3: Pulse deassert_cs = 1 -> cs_n = 1
        
        $display("--- Starting Test 3: Deassert Chip Select ---");
        @(negedge sys_clk);
        deassert_cs = 1'b1;
        @(posedge sys_clk);
        #1;
        deassert_cs = 1'b0;

        if (cs_n !== 1'b1) begin
            $display("FAIL [Test 3]: Expected cs_n=1 immediately after deassert_cs pulse, got cs_n=%b", cs_n);
            error_cnt = error_cnt + 1;
        end

        for (i = 0; i < 5; i = i + 1) begin
            @(posedge sys_clk);
            #1;
            if (cs_n !== 1'b1) begin
                $display("FAIL [Test 3]: cs_n failed to hold high on hold cycle %0d (cs_n=%b)", i + 1, cs_n);
                error_cnt = error_cnt + 1;
            end
        end

        if (error_cnt == 0)
            $display("PASS [Test 3]: cs_n returned to 1 and held high across multiple cycles.");


        if (error_cnt == 0)
            $display("=== ALL tb_spi_cs_ctrl TESTS PASSED (0 errors) ===");
        else
            $display("=== tb_spi_cs_ctrl FAILED with %0d error(s) ===", error_cnt);

        $finish;
    end

endmodule
