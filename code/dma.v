module dma (
    input             clk,
    input             reset,
    input             sel,
    input             we,
    input      [ 4:0] addr,
    input      [31:0] wdata,
    output reg [31:0] rdata,
    output            irq,
    input      [ 3:0] ready,
    output            req,
    input             gnt,
    output     [31:0] bus_addr,
    output            bus_we,
    output     [31:0] bus_wdata,
    input      [31:0] bus_rdata,
    output            ram_we,
    output     [31:0] ram_addr,
    output     [ 7:0] ram_wdata,
    input      [31:0] ram_word
);

    localparam idle = 0, read = 1, waiting = 2, write = 3, kick = 4, dev_read = 5, ram_write = 6;

    reg  [2:0] present;
    reg  [7:0] data;
    wire       last;
    reg [31:0] ram, dev, count;
    reg dir, kick_en, ie, done;
    reg  [1:0] rs;
    wire       busy;

    assign busy      = (present != idle);
    assign last      = (count == 1);
    assign irq       = done & ie;
    assign req       = ready[rs] & ((present == write) | (present == kick) | (present == dev_read));
    assign bus_addr  = dev;
    assign bus_we    = (present == write) | (present == kick);
    assign bus_wdata = (present == kick) ? {24'h0, 8'hFF} : {24'h0, data};
    assign ram_we    = (present == ram_write);
    assign ram_addr  = ram;
    assign ram_wdata = data;

    always @(posedge clk) begin
        if (reset) begin
            ram     <= 0;
            dev     <= 0;
            count   <= 0;
            dir     <= 0;
            kick_en <= 0;
            ie      <= 0;
            done    <= 0;
            rs      <= 0;
            present <= idle;
            data    <= 0;
        end else begin
            if (sel & we & (addr == 5'h10) & wdata[1]) done <= 0;
            case (present)
                idle: begin
                    if (sel & we) begin
                        case (addr)
                            5'h00:   ram <= wdata;
                            5'h04:   dev <= wdata;
                            5'h08:   count <= wdata;
                            5'h0C: begin
                                dir     <= wdata[1];
                                kick_en <= wdata[2];
                                ie      <= wdata[3];
                                rs      <= wdata[5:4];
                                if (wdata[0] & (count != 0)) begin
                                    done <= 0;
                                    if (wdata[1] == 0) present <= read;
                                    else if (wdata[2]) present <= kick;
                                    else present <= dev_read;
                                end
                            end
                            default: ;
                        endcase
                    end
                end

                read: begin
                    present <= waiting;
                end

                waiting: begin
                    data    <= ram_word >> (8 * ram_addr[1:0]);
                    present <= write;
                end

                write: begin
                    if (gnt) begin
                        ram   <= ram + 1;
                        count <= count - 1;
                        if (last) begin
                            done    <= 1;
                            present <= idle;
                        end else present <= read;
                    end
                end

                kick: begin
                    if (gnt) begin
                        present <= dev_read;
                    end
                end

                dev_read: begin
                    if (gnt) begin
                        data    <= bus_rdata[7:0];
                        present <= ram_write;
                    end
                end

                ram_write: begin
                    ram   <= ram + 1;
                    count <= count - 1;
                    if (last) begin
                        done    <= 1;
                        present <= idle;
                    end else if (kick_en) present <= kick;
                    else present <= dev_read;
                end

                default: present <= idle;
            endcase
        end
    end

    always @(*) begin
        case (addr)
            5'h00:   rdata = ram;
            5'h04:   rdata = dev;
            5'h08:   rdata = count;
            5'h0C:   rdata = {26'h0, rs, ie, kick_en, dir, 1'b0};
            5'h10:   rdata = {30'h0, done, busy};
            default: rdata = 32'h0;
        endcase
    end

endmodule
