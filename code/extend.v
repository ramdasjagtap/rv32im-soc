module extend (
    input      [31:7] instr,
    input      [ 2:0] immsrc,
    output reg [31:0] immext
);

    always @(*) begin
        case (immsrc)
            3'b000: begin
                immext = {{20{instr[31]}}, instr[31:20]};
            end  // I-type

            3'b001: begin
                immext = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            end  // S-type

            3'b010: begin
                immext = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0};
            end  // B-type

            3'b011: begin
                immext = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21], 1'b0};
            end  // J-type

            3'b100: begin
                immext = {instr[31:12], 12'b0};
            end
            3'b111: begin
                immext = 32'd4;
            end

            default: begin
                immext = 32'hx;
            end
        endcase
    end

endmodule
