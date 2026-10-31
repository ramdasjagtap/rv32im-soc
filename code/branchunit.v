module branchunit(
	input [2:0] funct3,
	input zero,
	input Branch,
	input Jump,
	output PCSrc
);


// branch
    reg BranchTaken;
    always @(*) begin
        case(funct3)
            3'b000: BranchTaken = zero;   // beq
            3'b001: BranchTaken = !zero;  // bne
            3'b100: BranchTaken = !zero;  // blt
            3'b101: BranchTaken = zero;   // bge
            3'b110: BranchTaken = !zero;  // bltu
            3'b111: BranchTaken = zero;   // bgeu
            default: BranchTaken = 1'b0;
        endcase
    end

    // Branch & Jump PC control
    assign PCSrc = (Branch & BranchTaken) | Jump;

endmodule
