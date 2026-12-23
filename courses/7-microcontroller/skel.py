"""Skeletons shown in course 7, with blanks. The answers are on the course page, under each listing."""
SK = {}
SK['i2c'] = ('''    reg  busy_d, done, ie;
    wire finished, clr;

    assign finished = ___A___ & ___B___;                       // busy went 1 -> 0
    assign clr      = sel & we & (addr == 4'hC) & ___C___;     // write 1 to clear
    assign irq      = ___D___ & ___E___;

    always @(posedge clk) begin
        if (reset) begin
            busy_d <= 0;
            done   <= 0;
            ie     <= 0;
        end else begin
            busy_d <= busy;
            done   <= (done & ~clr & ~start) | ___F___;        // set wins over clear
            if (sel & we & (addr == 4'hC)) ie <= wdata[0];
        end
    end
''',)
SK['intc'] = ('''module intc (
    input             clk,
    input             reset,
    input             sel,
    input             we,
    input      [ 3:0] addr,
    input      [31:0] wdata,
    output reg [31:0] rdata,
    input      [31:0] src,      // one wire per device; src[0] is always 0
    output            irq       // to the CPU: irq_ext
);

    reg  [31:0] enable;
    wire [31:0] active;
    reg  [ 4:0] id;
    integer     i;

    assign active = ___A___ & ___B___;
    assign irq    = ___C___;                       // any active source?

    always @(posedge clk) begin
        if (reset) enable <= 32'h0000_0006;        // UART and GPIO on: old programs still work
        else if (sel & we & (addr == 4'h4)) enable <= wdata;
    end

    // priority encoder: the LOWEST active number wins
    always @(*) begin
        id = 0;                                    // 0 = nobody
        for (i = ___D___; i > 0; i = i - 1)
            if (active[i]) id = i[4:0];
    end

    always @(*) begin
        case (addr)
            4'h0:    rdata = src;                  // PENDING
            4'h4:    rdata = enable;               // ENABLE
            4'h8:    rdata = ___E___;              // CLAIM
            default: rdata = 32'b0;
        endcase
    end

endmodule
''',)
SK['pwm'] = ('''module pwm (
    input             clk,
    input             reset,
    input             sel,
    input             we,
    input      [ 4:0] addr,
    input      [31:0] wdata,
    output reg [31:0] rdata,
    output     [ 3:0] pwm_out,
    output     [ 3:0] pwm_en
);

    reg  [31:0] period, period_s;                  // _s: the copy in use (shadow)
    reg  [31:0] duty[0:3], duty_s[0:3];
    reg  [31:0] cnt;
    reg  [ 3:0] en;
    wire        last;
    integer     i;

    assign last = (cnt == ___A___);

    always @(posedge clk) begin
        if (reset) begin
            period   <= 50000;
            period_s <= 50000;
            cnt      <= 0;
            en       <= 0;
            for (i = 0; i < 4; i = i + 1) begin
                duty[i]   <= 0;
                duty_s[i] <= 0;
            end
        end else begin
            if (sel & we) begin
                case (addr)
                    5'h00: period <= wdata;
                    5'h04: en <= wdata[3:0];
                    5'h10, 5'h14, 5'h18, 5'h1C: duty[___B___] <= wdata;
                    default: ;
                endcase
            end
            if (last | (en == 0)) begin            // a period ends: take the new values
                cnt      <= ___C___;
                period_s <= period;
                for (i = 0; i < 4; i = i + 1) duty_s[i] <= ___D___;
            end else cnt <= cnt + 1;
        end
    end

    genvar g;
    generate
        for (g = 0; g < 4; g = g + 1) begin : ch
            assign pwm_out[g] = en[g] & (cnt < ___E___);
        end
    endgenerate
    assign pwm_en = en;

    always @(*) begin
        case (addr)
            5'h00:   rdata = period;
            5'h04:   rdata = {28'b0, en};
            5'h10, 5'h14, 5'h18, 5'h1C: rdata = duty[addr[3:2]];
            default: rdata = 32'b0;
        endcase
    end

endmodule
''',)
SK['imem'] = ('''    (* ram_style = "block" *) reg [31:0] instr_ram[0:MEM_SIZE-1];

    // port A: fetch. instr IS the old InstrD register now.
    always @(posedge clk) begin
        if (___A___) instr <= instr_ram[instr_addr[AW+1:2]];
    end

    // port B: the bootloader writes programs here
    always @(posedge clk) begin
        if (we) instr_ram[___B___] <= wdata;
    end
''',)
SK['dmem'] = ('''    (* ram_style = "block" *) reg [31:0] dmem_arr[0:MEM_SIZE-1];

    reg [31:0] word;                               // the BRAM output register = ReadDataW
    reg [ 2:0] funct3_w;                           // travel with the load into write-back
    reg [ 1:0] offset_w;

    always @(posedge clk) begin                    // port A: the CPU
        word     <= dmem_arr[word_addr];
        funct3_w <= ___A___;
        offset_w <= ___B___;
        if (wr_en) begin
            if (byte_en[0]) dmem_arr[word_addr][ 7: 0] <= wdata_shifted[ 7: 0];
            if (byte_en[1]) dmem_arr[word_addr][15: 8] <= wdata_shifted[15: 8];
            if (byte_en[2]) dmem_arr[word_addr][23:16] <= wdata_shifted[23:16];
            if (byte_en[3]) dmem_arr[word_addr][31:24] <= wdata_shifted[31:24];
        end
    end

    wire [31:0] shifted = word >> (8 * ___C___);   // then the same case as today,
                                                   // but on funct3_w
''',)
SK['adc'] = ('''module adc (
    input             clk,
    input             reset,
    input             sel,
    input             we,
    input      [ 5:0] addr,
    input      [31:0] wdata,
    output reg [31:0] rdata,
    output            irq,
    // to the XADC in fpga_top
    input             eoc,        // 1 for one clock: a conversion has ended
    input      [ 4:0] channel,    // of which channel
    output reg        den,        // 1 for one clock: read a register, please
    output reg [ 6:0] daddr,      // which register
    input             drdy,       // 1 for one clock: the answer is on dout
    input      [15:0] dout
);

    reg [11:0] result[0:6];       // A0..A5, then the chip temperature
    reg [ 2:0] idx, cur;
    reg        known, new_r, ie;
    integer    i;

    always @(*) begin             // XADC channel number -> our number
        known = 1;
        case (channel)
            5'd17:   idx = 0;     // A0 is VAUX1:  16 + 1
            5'd25:   idx = 1;     // A1 is VAUX9
            5'd22:   idx = 2;     // A2 is VAUX6
            5'd31:   idx = 3;     // A3 is VAUX15
            5'd21:   idx = 4;     // A4 is VAUX5
            5'd29:   idx = 5;     // A5 is VAUX13
            5'd0:    idx = 6;     // the temperature sensor
            default: begin
                idx   = 0;
                known = 0;
            end
        endcase
    end

    assign irq = new_r & ie;

    always @(posedge clk) begin
        if (reset) begin
            den   <= 0;
            daddr <= 0;
            cur   <= 0;
            new_r <= 0;
            ie    <= 0;
            for (i = 0; i < 7; i = i + 1) result[i] <= 0;
        end else begin
            den <= ___A___ & known;                // ask as soon as a conversion ends
            if (eoc & known) begin
                daddr <= {2'b00, ___B___};
                cur   <= idx;                      // remember whose answer will come
            end
            if (sel & we & (addr == 6'h00) & wdata[0]) new_r <= 0;
            if (sel & we & (addr == 6'h04)) ie <= wdata[0];
            if (___C___) begin
                result[cur] <= dout[___D___];      // 12 bits, left-justified in 16
                if (cur == 0) new_r <= 1;          // a new A0 sample
            end
        end
    end

    always @(*) begin
        if (addr == 6'h00) rdata = {31'b0, new_r};
        else if (addr == 6'h04) rdata = {31'b0, ie};
        else if (addr >= 6'h10 && addr < 6'h2C) rdata = {20'b0, result[addr[5:2] - 4]};
        else rdata = 32'b0;
    end

endmodule
''',)
SK['dma'] = ('''module dma (
    input             clk,
    input             reset,
    input             sel,                         // the CPU side: registers
    input             we,
    input      [ 4:0] addr,
    input      [31:0] wdata,
    output reg [31:0] rdata,
    output            irq,
    input      [ 3:0] ready,                       // device can take / has a byte
    output            req,                         // the device bus, please
    input             gnt,                         // it is yours in this clock
    output     [31:0] bus_addr,
    output            bus_we,
    output     [31:0] bus_wdata,
    input      [31:0] bus_rdata,
    output            ram_we,                      // port B of dmem
    output     [31:0] ram_addr,
    output     [ 7:0] ram_wdata,
    input      [31:0] ram_word
);

    localparam idle = 0, ram_read = 1, ram_wait = 2, dev_write = 3,
               kick = 4, dev_read = 5, ram_write = 6;

    reg [ 2:0] present;
    reg [31:0] ram, dev, count;
    reg        dir, kick_en, ie, done;
    reg [ 1:0] rs;                                 // which ready line to watch
    reg [ 7:0] data;
    wire       busy, last;

    assign busy      = (present != idle);
    assign last      = (count == ___A___);
    assign irq       = done & ie;

    assign req       = ready[rs] & ((present == dev_write) | (present == kick) | (present == dev_read));
    assign bus_addr  = dev;
    assign bus_we    = (present == dev_write) | (present == ___B___);
    assign bus_wdata = (present == kick) ? 32'h0000_00FF : {24'b0, data};
    assign ram_addr  = ram;
    assign ram_we    = (present == ___C___);
    assign ram_wdata = data;

    always @(posedge clk) begin
        if (reset) begin
            present <= idle;
            ram     <= 0;
            dev     <= 0;
            count   <= 0;
            dir     <= 0;
            kick_en <= 0;
            ie      <= 0;
            done    <= 0;
            rs      <= 0;
            data    <= 0;
        end else begin
            if (sel & we & (addr == 5'h10) & wdata[1]) done <= 0;

            case (present)
                idle: if (sel & we) begin
                    case (addr)
                        5'h00: ram <= wdata;
                        5'h04: dev <= wdata;
                        5'h08: count <= wdata;
                        5'h0C: begin
                            dir     <= wdata[1];
                            kick_en <= wdata[2];
                            ie      <= wdata[3];
                            rs      <= wdata[5:4];
                            if (wdata[0] & (count != 0)) begin
                                done    <= 0;
                                present <= ~wdata[1] ? ram_read : wdata[2] ? kick : dev_read;
                            end
                        end
                        default: ;
                    endcase
                end

                // RAM -> device
                ram_read: present <= ram_wait;     // port B takes the address now ...
                ram_wait: begin                    // ... and ram_word is valid here
                    data    <= ram_word >> (8 * ___D___);
                    present <= dev_write;
                end
                dev_write: if (___E___) begin
                    ram   <= ram + 1;
                    count <= count - 1;
                    if (last) begin
                        present <= idle;
                        done    <= 1;
                    end else present <= ram_read;
                end

                // device -> RAM
                kick: if (gnt) present <= dev_read;
                dev_read: if (gnt) begin
                    data    <= ___F___;
                    present <= ram_write;
                end
                ram_write: begin
                    ram   <= ram + 1;
                    count <= count - 1;
                    if (last) begin
                        present <= idle;
                        done    <= 1;
                    end else present <= kick_en ? kick : dev_read;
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
            5'h0C:   rdata = {26'b0, rs, ie, kick_en, dir, 1'b0};
            5'h10:   rdata = {30'b0, done, busy};
            default: rdata = 32'b0;
        endcase
    end

endmodule
''',)
