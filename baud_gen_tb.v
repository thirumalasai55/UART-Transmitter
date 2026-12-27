`timescale 1ns/1ps

module baud_gen_tb;
    parameter CLK_FREQ      = 50000000;
    parameter BAUD_RATE     = 115200;
    parameter DIVISOR       = CLK_FREQ / BAUD_RATE; // 434
    parameter real CLK_PERIOD_NS = 1e9 / CLK_FREQ;    // 20.0 ns

    reg  clk;
    reg  rst;
    wire tick;

    integer cycle_count;
    integer tick_count;
    integer last_tick_cycle;
    integer next_cycle_count;
    integer period;

    baud_gen #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) dut (
        .clk(clk),
        .rst(rst),
        .tick(tick)
    );

    // 50 MHz clock generation
    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD_NS / 2.0) clk = ~clk;
    end

    // Cycle counter & self-checking tick spacing monitor
    always @(posedge clk) begin
        if (rst) begin
            cycle_count     <= 0;
            tick_count      <= 0;
            last_tick_cycle <= -1;
            #1;
            if (tick !== 1'b0) begin
                $display("ERROR @ %0t ns: tick not 0 during reset", $time);
                $finish;
            end
        end else begin
            next_cycle_count = cycle_count + 1;
            cycle_count <= next_cycle_count;

            #1;
            if (tick === 1'b1) begin
                tick_count <= tick_count + 1;
                if (last_tick_cycle >= 0) begin
                    period = next_cycle_count - last_tick_cycle;
                    if (period !== DIVISOR) begin
                        $display("ERROR @ %0t ns: expected tick period %0d cycles, got %0d",
                                 $time, DIVISOR, period);
                        $finish;
                    end
                end
                last_tick_cycle <= next_cycle_count;
            end
        end
    end

    // Stimulus and waveform dump
    initial begin
        $dumpfile("baud_gen_tb.vcd");
        $dumpvars(0, baud_gen_tb);

        rst = 1'b1;
        repeat (5) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;

        // Run for ~12 bit periods
        repeat (DIVISOR * 12 + 10) @(posedge clk);

        if (tick_count < 11) begin
            $display("ERROR: too few ticks observed (%0d)", tick_count);
            $finish;
        end

        // Mid-run synchronous reset check
        @(negedge clk);
        rst = 1'b1;
        @(posedge clk);
        #1;
        if (tick !== 1'b0 || dut.cnt !== 0) begin
            $display("ERROR: mid-run reset failed (tick=%b, cnt=%0d)", tick, dut.cnt);
            $finish;
        end

        @(negedge clk);
        rst = 1'b0;
        repeat (DIVISOR * 2 + 5) @(posedge clk);

        $display("PASS: observed %0d ticks with exact period %0d cycles", tick_count, DIVISOR);
        $finish;
    end
endmodule
