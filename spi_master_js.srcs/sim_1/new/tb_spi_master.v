`timescale 1ns / 1ps

module tb_spi_master;

    reg         sys_clk;
    reg         sys_rst_n;
    reg         spi_en;
    reg  [7:0]  clk_div;
    reg         start;
    reg  [15:0] tx_data;
    reg         miso;

    wire        cs_n;
    wire        sclk;
    wire        mosi;
    wire [15:0] rx_data;
    wire        busy;
    wire        done;

    reg  [15:0] slave_tx_word;
    integer     slave_bit_idx;

    reg  [15:0] captured_mosi;
    integer     rise_edge_cnt;
    integer     fall_edge_cnt;
    reg         cs_asserted_before_first_fall;
    integer     i;
    integer     error_cnt;

    spi_master RB_spi_master (
        .sys_clk   (sys_clk),
        .sys_rst_n (sys_rst_n),
        .spi_en    (spi_en),
        .clk_div   (clk_div),
        .start     (start),
        .tx_data   (tx_data),
        .miso      (miso),
        .cs_n      (cs_n),
        .sclk      (sclk),
        .mosi      (mosi),
        .rx_data   (rx_data),
        .busy      (busy),
        .done      (done)
    );

    // 125 MHz
    initial sys_clk = 1'b0;
    always #4 sys_clk = ~sys_clk;

    always @(negedge sclk or posedge cs_n) begin
        if (cs_n) begin
            slave_bit_idx <= 15;
            miso          <= 1'b0;
        end else begin
            miso <= slave_tx_word[slave_bit_idx];
            if (slave_bit_idx > 0)
                slave_bit_idx <= slave_bit_idx - 1;
        end
    end

    always @(posedge sclk) begin
        if (!cs_n) begin
            captured_mosi[15 - rise_edge_cnt] <= mosi;
            rise_edge_cnt <= rise_edge_cnt + 1;
        end
    end

    always @(negedge sclk) begin
        if (fall_edge_cnt == 0) begin
            if (cs_n === 1'b0)
                cs_asserted_before_first_fall <= 1'b1;
            else
                cs_asserted_before_first_fall <= 1'b0;
        end
        fall_edge_cnt <= fall_edge_cnt + 1;
    end

    task pulse_start;
        begin
            @(negedge sys_clk);
            start = 1'b1;
            @(posedge sys_clk);
            #1;
            start = 1'b0;
        end
    endtask

    initial begin
        error_cnt                     = 0;
        sys_rst_n                     = 1'b0;
        spi_en                        = 1'b0;
        clk_div                       = 8'd2;
        start                         = 1'b0;
        tx_data                       = 16'h0000;
        slave_tx_word                 = 16'h0000;
        slave_bit_idx                 = 15;
        captured_mosi                 = 16'h0000;
        rise_edge_cnt                 = 0;
        fall_edge_cnt                 = 0;
        cs_asserted_before_first_fall = 1'b0;

        // Test 1: Assert reset for 5 clock cycles & verify post-reset outputs
        $display("--- Starting Test 1: Reset Behavior ---");
        repeat (5) @(posedge sys_clk);
        #1;
        sys_rst_n = 1'b1;

        @(posedge sys_clk);
        #1;
        if (cs_n !== 1'b1 || sclk !== 1'b1 || busy !== 1'b0 || mosi !== 1'b0) begin
            $display("FAIL [Test 1]: Expected cs_n=1, sclk=1, busy=0, mosi=0 after reset, got cs_n=%b, sclk=%b, busy=%b, mosi=%b",
                     cs_n, sclk, busy, mosi);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS [Test 1]: cs_n=1, sclk=1, busy=0, mosi=0 verified after reset release.");
        end

        // Test 2/3: Complete 16-bit TX (0xA5C3) & ADC RX (16'h1940)
        $display("--- Starting Test 2 & 3: Full 16-Bit Transfer (TX=0xA5C3, RX=0x1940) ---");
        clk_div                       = 8'd2;
        spi_en                        = 1'b1;
        tx_data                       = 16'hA5C3; // 1010 0101 1100 0011
        slave_tx_word                 = 16'h1940; // 0001 1001 0100 0000
        slave_bit_idx                 = 15;
        captured_mosi                 = 16'h0000;
        rise_edge_cnt                 = 0;
        fall_edge_cnt                 = 0;
        cs_asserted_before_first_fall = 1'b0;

        pulse_start();

        @(posedge done);
        @(posedge sys_clk);
        #1;

        if (!cs_asserted_before_first_fall) begin
            $display("FAIL [Test 2]: cs_n was not asserted low before first SCLK falling edge.");
            error_cnt = error_cnt + 1;
        end
        if (rise_edge_cnt !== 16) begin
            $display("FAIL [Test 2]: Expected 16 SCLK rising edges, counted %0d.", rise_edge_cnt);
            error_cnt = error_cnt + 1;
        end
        if (captured_mosi !== 16'hA5C3) begin
            $display("FAIL [Test 2]: Expected MOSI=0xA5C3, captured 0x%04h.", captured_mosi);
            error_cnt = error_cnt + 1;
        end
        if (cs_n !== 1'b1) begin
            $display("FAIL [Test 2]: Expected cs_n=1 after 16th SCLK rising edge, got cs_n=%b.", cs_n);
            error_cnt = error_cnt + 1;
        end
        if (error_cnt == 0)
            $display("PASS [Test 2]: CS framing and MSB-first MOSI transfer (0xA5C3) verified.");

        if (rx_data !== 16'h1940) begin
            $display("FAIL [Test 3]: Expected rx_data=0x1940 after done pulse, got rx_data=0x%04h.", rx_data);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS [Test 3]: rx_data=0x1940 (ADC bits [12:5] = 0x%02h = %0d) verified.",
                     rx_data[12:5], rx_data[12:5]);
        end

        // Test 4: Assert start while busy=1 -> ongoing completes, no second transfer
        $display("--- Starting Test 4: Ignore Start While Busy ---");
        tx_data       = 16'h3C5A;
        slave_tx_word = 16'hA5A5;
        slave_bit_idx = 15;
        captured_mosi = 16'h0000;
        rise_edge_cnt = 0;
        fall_edge_cnt = 0;

        pulse_start();

        // Wait until 5 SCLK rising edges have completed (mid-transfer, busy == 1)
        wait (rise_edge_cnt == 5);
        if (busy !== 1'b1) begin
            $display("FAIL [Test 4]: Expected busy=1 mid-transfer.");
            error_cnt = error_cnt + 1;
        end

        
        pulse_start();


        @(posedge done);
        @(posedge sys_clk);
        #1;

        if (captured_mosi !== 16'h3C5A || rx_data !== 16'hA5A5) begin
            $display("FAIL [Test 4]: Ongoing transfer corrupted after mid-transfer start (MOSI=0x%04h, RX=0x%04h).",
                     captured_mosi, rx_data);
            error_cnt = error_cnt + 1;
        end

        // 15 idles to confirm no queued/second transfer starts
        for (i = 0; i < 15; i = i + 1) begin
            if (busy !== 1'b0 || cs_n !== 1'b1 || sclk !== 1'b1 || done !== 1'b0) begin
                $display("FAIL [Test 4]: Spurious second transfer detected on idle cycle %0d (busy=%b, cs_n=%b).",
                         i + 1, busy, cs_n);
                error_cnt = error_cnt + 1;
            end
            @(posedge sys_clk);
            #1;
        end

        if (error_cnt == 0)
            $display("PASS [Test 4]: Ongoing transfer completed cleanly and extra start pulse was dropped.");

        // Test 5: Two back-to-back transfers with >= 5 clock cycles idle between them
        $display("--- Starting Test 5: Back-to-Back Transfers with >= 5 Idle Cycles ---");
        // Transfer A
        tx_data       = 16'h1234;
        slave_tx_word = 16'h4321;
        slave_bit_idx = 15;
        captured_mosi = 16'h0000;
        rise_edge_cnt = 0;

        pulse_start();
        @(posedge done);
        @(posedge sys_clk);
        #1;

        if (captured_mosi !== 16'h1234 || rx_data !== 16'h4321) begin
            $display("FAIL [Test 5]: First back-to-back transfer mismatch (MOSI=0x%04h, RX=0x%04h).",
                     captured_mosi, rx_data);
            error_cnt = error_cnt + 1;
        end

        // Idle gap of 6 sys_clk cycles (>= 5 required); check sclk=1 and cs_n=1 throughout
        for (i = 0; i < 6; i = i + 1) begin
            if (sclk !== 1'b1 || cs_n !== 1'b1 || busy !== 1'b0) begin
                $display("FAIL [Test 5]: Expected sclk=1, cs_n=1, busy=0 during idle cycle %0d (sclk=%b, cs_n=%b, busy=%b).",
                         i + 1, sclk, cs_n, busy);
                error_cnt = error_cnt + 1;
            end
            @(posedge sys_clk);
            #1;
        end

        // transfer B
        tx_data       = 16'h5678;
        slave_tx_word = 16'h8765;
        slave_bit_idx = 15;
        captured_mosi = 16'h0000;
        rise_edge_cnt = 0;

        pulse_start();
        @(posedge done);
        @(posedge sys_clk);
        #1;

        if (captured_mosi !== 16'h5678 || rx_data !== 16'h8765) begin
            $display("FAIL [Test 5]: Second back-to-back transfer mismatch (MOSI=0x%04h, RX=0x%04h).",
                     captured_mosi, rx_data);
            error_cnt = error_cnt + 1;
        end else if (error_cnt == 0) begin
            $display("PASS [Test 5]: Back-to-back transfers and >= 5-cycle idle bus state (sclk=1, cs_n=1) verified.");
        end

        // Test 6: spi_en = 0 and pulse start -> no transfer
        $display("--- Starting Test 6: Start Ignored When spi_en = 0 ---");
        @(negedge sys_clk);
        spi_en = 1'b0;
        @(posedge sys_clk);
        #1;

        pulse_start();

        for (i = 0; i < 15; i = i + 1) begin
            if (busy !== 1'b0 || cs_n !== 1'b1 || sclk !== 1'b1 || done !== 1'b0) begin
                $display("FAIL [Test 6]: Transfer started despite spi_en=0 on cycle %0d (busy=%b, cs_n=%b).",
                         i + 1, busy, cs_n);
                error_cnt = error_cnt + 1;
            end
            @(posedge sys_clk);
            #1;
        end

        if (error_cnt == 0)
            $display("PASS [Test 6]: No transfer initiated when spi_en=0 (busy=0, cs_n=1).");


        if (error_cnt == 0)
            $display("=== ALL tb_spi_master TESTS PASSED (0 errors) ===");
        else
            $display("=== tb_spi_master FAILED with %0d error(s) ===", error_cnt);

        $finish;
    end

endmodule
