module divider (
    input  wire        clk,
    input  wire        reset,
    input  wire        start,
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [ 1:0] op,
    output reg         busy,
    output reg         done,
    output reg  [31:0] result
);

    // registers
    reg [31:0] q, r, d, a_orig;
    reg [5:0] count;
    reg neg_q, neg_r, is_rem, b_zero;

    // wires
    wire        signed_op = (op[0] == 1'b0);
    wire [31:0] abs_a = (signed_op & a[31]) ? -a : a;
    wire [31:0] abs_b = (signed_op & b[31]) ? -b : b;
    wire [32:0] trail = {r, q[31]};
    wire [32:0] diff = trail - {1'b0, d};
    wire        fits = (~diff[32]);

    // FSM logic
    always @(posedge clk or posedge reset) begin

        if (reset) begin
            busy  <= 1'b0;
            done  <= 1'b0;
            count <= 0;
        end else if (start) begin
            q      <= abs_a;
            d      <= abs_b;
            r      <= 0;
            count  <= 0;
            neg_q  <= (signed_op & (a[31] ^ b[31]));
            neg_r  <= (signed_op & a[31]);
            is_rem <= op[1];
            b_zero <= (b == 0);
            a_orig <= a;
            busy   <= 1;
            done   <= 0;
        end else if (busy) begin
            r     <= fits ? diff[31:0] : trail[31:0];
            q     <= {q[30:0], ~diff[32]};
            count <= count + 1;
            if (count == 31) begin
                busy <= 0;
                done <= 1;
            end
        end else begin
            done <= 0;
        end

    end

    // combinational logic
    always @(*) begin
        if (b_zero) result = is_rem ? a_orig : 32'hFFFFFFFF;
        else if (is_rem) result = neg_r ? -r : r;
        else result = neg_q ? -q : q;
    end

endmodule
