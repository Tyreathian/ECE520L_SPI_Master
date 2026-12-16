`timescale 1ns / 1ps

module tb_spi_fsm;

    reg  sys_clk;
    reg  sys_rst_n;
    reg  spi_en;
    reg  start;
    reg  fall_en;
    reg  rise_en;

    wire sclk;
    wire clk_div_en;
    wire load;
    wire latch_rx;
    wire assert_cs;
    wire deassert_cs;
    wire busy;
    wire done;

    localparam [1:0] IDLE     = 2'b00,
                     TRANSFER = 2'b01,
                     DONE     = 2'b10;

    integer i;
    integer error_cnt;

    spi_fsm RB_spi_fsm (
        .sys_clk     (sys_clk),
        .sys_rst_n   (sys_rst_n),
        .spi_en      (spi_en),
        .start       (start),
        .fall_en     (fall_en),
        .rise_en     (rise_en),
        .sclk        (sclk),
        .clk_div_en  (clk_div_en),
        .load        (load),
        .latch_rx    (latch_rx),
        .assert_cs   (assert_cs),
        .deassert_cs (deassert_cs),
        .busy        (busy),
        .done        (done)
    );

    // 125 MHz
    initial sys_clk = 1'b0;
    always #4 sys_clk = ~sys_clk;

    initial begin
        error_cnt = 0;
        sys_rst_n = 1'b0;
        spi_en    = 1'b0;
        start     = 1'b0;
        fall_en   = 1'b0;
        rise_en   = 1'b0;
        i = 0;

        // Test 1: Assert reset for 5 clock cycles, sclk=1, busy=0, done=0
        $display("--- Starting Test 1: Reset Behavior ---");
        repeat (5) @(posedge sys_clk);
        #1;
        sys_rst_n = 1'b1;

        @(posedge sys_clk);
        #1;
        if (sclk !== 1'b1 || busy !== 1'b0 || done !== 1'b0) begin
            $display("FAIL [Test 1]: Expected sclk=1, busy=0, done=0 after reset, got sclk=%b, busy=%b, done=%b",
                     sclk, busy, done);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS [Test 1]: sclk=1, busy=0, done=0 verified after reset release.");
        end

        // Test 2/3
        $display("--- Starting Test 2: Start Handshake & TRANSFER State ---");
        @(negedge sys_clk);
        spi_en = 1'b1;
        start  = 1'b1;

        @(posedge sys_clk);
        #1;
        start = 1'b0;

        if (RB_spi_fsm.state !== TRANSFER) begin
            $display("FAIL [Test 2]: Expected state=TRANSFER (01), got %b", RB_spi_fsm.state);
            error_cnt = error_cnt + 1;
        end
        if (busy !== 1'b1 || assert_cs !== 1'b1 || load !== 1'b1) begin
            $display("FAIL [Test 2]: Expected busy=1, assert_cs=1, load=1 on first TRANSFER cycle, got busy=%b, assert_cs=%b, load=%b",
                     busy, assert_cs, load);
            error_cnt = error_cnt + 1;
        end

        // Advance 1 cycle and assert_cs = 1 and then 0
        @(posedge sys_clk);
        #1;
        if (assert_cs !== 1'b0 || load !== 1'b0 || busy !== 1'b1) begin
            $display("FAIL [Test 2]: assert_cs or load held longer than 1 cycle (assert_cs=%b, load=%b, busy=%b)",
                     assert_cs, load, busy);
            error_cnt = error_cnt + 1;
        end

        for (i = 0; i < 16; i = i + 1) begin
            @(negedge sys_clk);
            fall_en = 1'b1;
            @(posedge sys_clk);
            #1;
            fall_en = 1'b0;

            if (sclk !== 1'b0) begin
                $display("FAIL [Test 2]: Expected sclk=0 after fall_en on bit %0d, got %b", i, sclk);
                error_cnt = error_cnt + 1;
            end

            @(negedge sys_clk);
            rise_en = 1'b1;
            @(posedge sys_clk);
            #1;
            rise_en = 1'b0;

            if (sclk !== 1'b1) begin
                $display("FAIL [Test 2]: Expected sclk=1 after rise_en on bit %0d, got %b", i, sclk);
                error_cnt = error_cnt + 1;
            end
        end

        if (error_cnt == 0)
            $display("PASS [Test 2]: TRANSFER transition, 1-cycle pulses, and 16 SCLK toggles verified.");

        $display("--- Starting Test 3: DONE State & Completion Pulses ---");
        // fsm should be done state
        if (RB_spi_fsm.state !== DONE) begin
            $display("FAIL [Test 3]: Expected state=DONE (10) after 16th rise_en, got %b", RB_spi_fsm.state);
            error_cnt = error_cnt + 1;
        end
        if (latch_rx !== 1'b1 || deassert_cs !== 1'b1 || done !== 1'b1 || sclk !== 1'b1) begin
            $display("FAIL [Test 3]: Expected latch_rx=1, deassert_cs=1, done=1, sclk=1 in DONE, got latch_rx=%b, deassert_cs=%b, done=%b, sclk=%b",
                     latch_rx, deassert_cs, done, sclk);
            error_cnt = error_cnt + 1;
        end

        @(posedge sys_clk);
        #1;
        if (latch_rx !== 1'b0 || deassert_cs !== 1'b0 || done !== 1'b0 || busy !== 1'b0 || sclk !== 1'b1) begin
            $display("FAIL [Test 3]: Expected pulses=0, busy=0, sclk=1 after DONE, got latch_rx=%b, deassert_cs=%b, done=%b, busy=%b, sclk=%b",
                     latch_rx, deassert_cs, done, busy, sclk);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS [Test 3]: DONE state, 1-cycle completion pulses, and busy deassertion verified.");
        end

        // Test 4: busy=1 -> request dropped and not queued
        $display("--- Starting Test 4: Ignore Start While Busy ---");
        @(negedge sys_clk);
        start = 1'b1;
        @(posedge sys_clk);
        #1;
        start = 1'b0;

        for (i = 0; i < 16; i = i + 1) begin
            @(negedge sys_clk);
            fall_en = 1'b1;

            if (i == 5)
                start = 1'b1;
            @(posedge sys_clk);
            #1;
            fall_en = 1'b0;
            start   = 1'b0;

            @(negedge sys_clk);
            rise_en = 1'b1;
            @(posedge sys_clk);
            #1;
            rise_en = 1'b0;
        end

        if (RB_spi_fsm.state !== DONE || done !== 1'b1) begin
            $display("FAIL [Test 4]: Ongoing transfer did not complete normally after mid-transfer start");
            error_cnt = error_cnt + 1;
        end

        @(posedge sys_clk);
        #1;
        for (i = 0; i < 5; i = i + 1) begin
            if (busy !== 1'b0 || assert_cs !== 1'b0 || load !== 1'b0 || clk_div_en !== 1'b0) begin
                $display("FAIL [Test 4]: Queued/spurious second transfer detected on cycle %0d (busy=%b)", i + 1, busy);
                error_cnt = error_cnt + 1;
            end
            @(posedge sys_clk);
            #1;
        end

        if (error_cnt == 0)
            $display("PASS [Test 4]: Mid-transfer start ignored and not queued.");

        if (error_cnt == 0)
            $display("=== ALL tb_spi_fsm TESTS PASSED (0 errors) ===");
        else
            $display("=== tb_spi_fsm FAILED with %0d error(s) ===", error_cnt);

        $finish;
    end

endmodule
