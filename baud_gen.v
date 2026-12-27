`timescale 1ns/1ps

module baud_gen #(
    parameter CLK_FREQ  = 50000000,
    parameter BAUD_RATE = 115200
)(
    input  wire clk,
    input  wire rst,
    output reg  tick
);
    localparam DIVISOR   = CLK_FREQ / BAUD_RATE;
    localparam MAX_COUNT = DIVISOR - 1;
    localparam CNT_WIDTH = $clog2(DIVISOR);

    reg [CNT_WIDTH-1:0] cnt;

    always @(posedge clk) begin
        if (rst) begin
            cnt  <= {CNT_WIDTH{1'b0}};
            tick <= 1'b0;
        end else if (cnt == MAX_COUNT) begin
            cnt  <= {CNT_WIDTH{1'b0}};
            tick <= 1'b1;
        end else begin
            cnt  <= cnt + 1'b1;
            tick <= 1'b0;
        end
    end
endmodule
