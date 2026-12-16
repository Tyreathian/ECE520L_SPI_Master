`timescale 1ns / 1ps

module spi_fsm (
    input  wire sys_clk,
    input  wire sys_rst_n,
    input  wire spi_en,
    input  wire start,
    input  wire fall_en,
    input  wire rise_en,

    output reg  sclk,
    output reg  clk_div_en,
    output reg  load,
    output reg  latch_rx,
    output reg  assert_cs,
    output reg  deassert_cs,
    output reg  busy,
    output reg  done
);

    localparam [1:0] IDLE     = 2'b00,
                     TRANSFER = 2'b01,
                     DONE     = 2'b10;

    reg [1:0] state, next_state;
    reg [4:0] bit_cnt;

    always @(posedge sys_clk) begin
        if (!sys_rst_n)
            state <= IDLE;
        else
            state <= next_state;
    end

    always @(*) begin
        next_state = state;
        case (state)
            IDLE: begin
                if (start && spi_en)
                    next_state = TRANSFER;
            end

            TRANSFER: begin
                if (rise_en && (bit_cnt == 5'd15))
                    next_state = DONE;
            end

            DONE: begin
                next_state = IDLE;
            end

            default: next_state = IDLE;
        endcase
    end

    always @(posedge sys_clk) begin
        if (!sys_rst_n) begin
            bit_cnt     <= 5'd0;
            sclk        <= 1'b1;
            busy        <= 1'b0;
            done        <= 1'b0;
            clk_div_en  <= 1'b0;
            load        <= 1'b0;
            assert_cs   <= 1'b0;
            deassert_cs <= 1'b0;
            latch_rx    <= 1'b0;
        end else begin
            load        <= 1'b0;
            assert_cs   <= 1'b0;
            deassert_cs <= 1'b0;
            latch_rx    <= 1'b0;
            done        <= 1'b0;

            case (state)
                IDLE: begin
                    bit_cnt    <= 5'd0;
                    sclk       <= 1'b1;
                    busy       <= 1'b0;
                    clk_div_en <= 1'b0;

                    if (start && spi_en) begin
                        load       <= 1'b1;
                        assert_cs  <= 1'b1;
                        busy       <= 1'b1;
                        clk_div_en <= 1'b1;
                    end
                end

                TRANSFER: begin
                    busy       <= 1'b1;
                    clk_div_en <= 1'b1;

                    if (fall_en) begin
                        sclk <= 1'b0;
                    end else if (rise_en) begin
                        sclk    <= 1'b1;
                        bit_cnt <= bit_cnt + 5'd1;

                        if (bit_cnt == 5'd15) begin
                            latch_rx    <= 1'b1;
                            done        <= 1'b1;
                            deassert_cs <= 1'b1;
                            clk_div_en  <= 1'b0;
                        end
                    end
                end

                DONE: begin
                    sclk       <= 1'b1;
                    busy       <= 1'b0;
                    clk_div_en <= 1'b0;
                    bit_cnt    <= 5'd0;
                end

                default: begin
                    sclk       <= 1'b1;
                    busy       <= 1'b0;
                    clk_div_en <= 1'b0;
                    bit_cnt    <= 5'd0;
                end
            endcase
        end
    end

endmodule
