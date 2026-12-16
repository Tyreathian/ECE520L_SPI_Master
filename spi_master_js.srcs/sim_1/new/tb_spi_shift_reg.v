`timescale 1ns / 1ps

module tb_spi_shift_reg;

    reg         sys_clk;
    reg         sys_rst_n;
    reg         load;
    reg         latch_rx;
    reg         fall_en;
    reg         rise_en;
    reg  [15:0] tx_data;
    reg         miso;

    wire        mosi;
    wire [15:0] rx_data;

    localparam [15:0] TEST_TX = 16'hA5C3; // 1010_0101_1100_0011

    integer bit_idx;
    integer error_cnt;

    spi_shift_reg RB_spi_shift_reg (
        .sys_clk   (sys_clk),
        .sys_rst_n (sys_rst_n),
        .load      (load),
        .latch_rx  (latch_rx),
        .fall_en   (fall_en),
        .rise_en   (rise_en),
        .tx_data   (tx_data),
        .miso      (miso),
        .mosi      (mosi),
        .rx_data   (rx_data)
    );

    // 125 MHz
    initial sys_clk = 1'b0;
    always #4 sys_clk = ~sys_clk;

    initial begin
        error_cnt = 0;
        sys_rst_n = 1'b0;
        load      = 1'b0;
        latch_rx  = 1'b0;
        fall_en   = 1'b0;
        rise_en   = 1'b0;
        tx_data   = 16'h0000;
        miso      = 1'b0;

        // test 1: Assert reset for 5 clock cycles
        
        $display("--- Starting Test 1: Reset Behavior ---");
        repeat (5) @(posedge sys_clk);
        #1;
        sys_rst_n = 1'b1;

        @(posedge sys_clk);
        #1;
        if (mosi !== 1'b0 || rx_data !== 16'h0000) begin
            $display("FAIL [Test 1]: Expected mosi=0, rx_data=0x0000 after reset, got mosi=%b, rx_data=0x%04h",
                     mosi, rx_data);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS [Test 1]: mosi=0 and rx_data=0x0000 verified after reset release.");
        end
        
        // Test 2/3: Load 0xA5C3, apply 16 fall_en/rise_en pairs, check MOSI & MISO
        
        $display("--- Starting Test 2 & 3: 16-Bit TX Shift (0xA5C3) & RX Capture (0xFF00) ---");

        // load = 1
        @(negedge sys_clk);
        tx_data = TEST_TX;
        load    = 1'b1;
        @(posedge sys_clk);
        #1;
        load    = 1'b0;

        // Apply 16 alternating fall_en / rise_en pulse pairs
        for (bit_idx = 15; bit_idx >= 0; bit_idx = bit_idx - 1) begin
            
            @(negedge sys_clk);
            fall_en = 1'b1;
            rise_en = 1'b0;
            
            if (bit_idx >= 8)
                miso = 1'b1;
            else
                miso = 1'b0;

            @(posedge sys_clk);
            #1;
            fall_en = 1'b0;

            
            @(negedge sys_clk);
            rise_en = 1'b1;
            
            if (mosi !== TEST_TX[bit_idx]) begin
                $display("FAIL [Test 2]: Bit %0d mismatch at rise_en: expected mosi=%b, got mosi=%b",
                         bit_idx, TEST_TX[bit_idx], mosi);
                error_cnt = error_cnt + 1;
            end

            @(posedge sys_clk);
            #1;
            rise_en = 1'b0;
        end

        if (error_cnt == 0)
            $display("PASS [Test 2]: All 16 MOSI bits matched 0xA5C3 (1010_0101_1100_0011) MSB-first.");

        // Assert latch_rx for 1 clock cycle check == 0xFF00
        @(negedge sys_clk);
        latch_rx = 1'b1;
        @(posedge sys_clk);
        #1;
        latch_rx = 1'b0;

        if (rx_data !== 16'hFF00) begin
            $display("FAIL [Test 3]: Expected rx_data=0xFF00 after latch_rx, got rx_data=0x%04h", rx_data);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS [Test 3]: rx_data=0xFF00 verified after latch_rx.");
        end

        if (error_cnt == 0)
            $display("=== ALL tb_spi_shift_reg TESTS PASSED (0 errors) ===");
        else
            $display("=== tb_spi_shift_reg FAILED with %0d error(s) ===", error_cnt);

        $finish;
    end

endmodule

