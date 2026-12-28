module soc #(
    parameter CLKS_PER_BIT = 868,
    TEXT_HEX = "rv32i_test.hex",
    DATA_HEX = ""
) (
    input  wire        clk,
    input  wire        reset,
    output wire        io_we,
    output wire [31:0] io_addr,
    output wire [31:0] io_wdata,
    input  wire [31:0] io_rdata,
    output             uart_tx,
    input              uart_rx,
    input  wire [31:0] gpio_in,
    output wire [31:0] gpio_out,
    output wire [31:0] gpio_dir,
    output wire        spi_sclk,
    output wire        spi_mosi,
    output wire        spi_cs_n,
    input  wire        spi_miso,
    input              i2c_sda_i,
    output             i2c_scl_o,
    output             i2c_sda_o,
    output wire [ 3:0] pwm_out,
    output wire [ 3:0] pwm_en,
    input              adc_eoc,
    input       [ 4:0] adc_channel,
    output             adc_den,
    output      [ 6:0] adc_daddr,
    input              adc_drdy,
    input       [15:0] adc_dout
);

    wire [31:0] Instr, ReadData;
    wire [ 2:0] MemFunct3;
    wire [31:0] ram_data;
    wire [31:0] PC;
    wire [31:0] ALUResult;
    wire        MemWrite;
    wire [31:0] WriteData, rdata;
    wire is_io, is_ram, is_uart, is_imem, is_timer;
    wire [31:0] timer_rdata;
    wire irq_timer, irq_ext;
    wire [31:0] gpio_rdata, spi_rdata, intc_rdata, pwm_rdata;
    wire is_gpio, is_spi, is_intc, is_pwm, is_adc;
    wire uart_irq, gpio_irq, spi_irq, i2c_irq;
    wire        is_i2c;
    wire [31:0] i2c_rdata;
    wire        InstrEn;
    wire [31:0] dev_rdata;
    reg  [31:0] dev_q;
    reg         ram_q;
    wire [31:0] adc_rdata;
    wire        adc_irq;

    wire MemRead, is_dma, dma_irq;
    wire uart_ready, spi_ready;
    wire cpu_dev, gnt, bus_we;
    wire dma_req, dma_we, dma_ram_we;
    wire [31:0] dma_addr, dma_wdata, dma_rdata;
    wire [31:0] dma_ram_addr, dma_ram_word;
    wire [ 7:0] dma_ram_wdata;
    reg         imem_q;
    wire [31:0] imem_data;

    assign cpu_dev = (MemWrite | MemRead) & (ALUResult[31:28] == 4'h1);
    assign gnt = dma_req & (~cpu_dev);
    assign bus_we = gnt ? dma_we : MemWrite;
    assign io_wdata = gnt ? dma_wdata : WriteData;
    assign io_addr = gnt ? dma_addr : ALUResult;
    assign io_we = bus_we & is_io;
    assign is_ram = (ALUResult[31:16] == 16'h0001);
    assign is_imem = (ALUResult[31:16] == 16'h0000);
    assign dev_rdata = is_uart ? rdata : is_timer ? timer_rdata :is_gpio ? gpio_rdata: is_spi ? spi_rdata: is_i2c ? i2c_rdata: is_intc? intc_rdata: is_pwm? pwm_rdata: is_adc? adc_rdata: is_dma ? dma_rdata : is_io ? io_rdata : 32'b0;
    assign ReadData = ram_q ? ram_data : imem_q ? imem_data : dev_q;

    always @(posedge clk) begin
        dev_q  <= dev_rdata;
        ram_q  <= is_ram;
        imem_q <= is_imem;
    end

    timer tm (
        .clk(clk),
        .reset(reset),
        .sel(is_timer),
        .we(bus_we),
        .addr(io_addr[3:0]),
        .wdata(io_wdata),
        .rdata(timer_rdata),
        .irq(irq_timer)
    );

    riscv cpu (
        .clk(clk),
        .reset(reset),
        .PC(PC),
        .Instr(Instr),
        .MemWrite(MemWrite),
        .ALUResult(ALUResult),
        .WriteData(WriteData),
        .ReadData(ReadData),
        .MemFunct3(MemFunct3),
        .irq_timer(irq_timer),
        .irq_ext(irq_ext),
        .InstrEn(InstrEn),
        .MemRead(MemRead)
    );

    imem #(
        .MEM_SIZE (16384),
        .INIT_FILE(TEXT_HEX)
    ) imem_u (
        .clk(clk),
        .we(MemWrite & is_imem),
        .waddr(ALUResult),
        .wdata(WriteData),
        .instr_addr(PC),
        .instr(Instr),
        .en(InstrEn),
        .data_word(imem_data),
        .funct3(MemFunct3)
    );

    dmem #(
        .MEM_SIZE (16384),
        .INIT_FILE(DATA_HEX)
    ) dmem_u (
        .clk(clk),
        .wr_en((is_ram & MemWrite)),
        .funct3(MemFunct3),
        .addr(ALUResult),
        .wr_data(WriteData),
        .rd_data(ram_data),
        .b_we(dma_ram_we),
        .b_addr(dma_ram_addr),
        .b_wdata(dma_ram_wdata),
        .b_word(dma_ram_word)
    );

    addr_decoder dec (
        .addr(io_addr),
        .is_ram(),
        .is_io(is_io),
        .is_uart(is_uart),
        .is_imem(),
        .is_timer(is_timer),
        .is_gpio(is_gpio),
        .is_spi(is_spi),
        .is_i2c(is_i2c),
        .is_intc(is_intc),
        .is_pwm(is_pwm),
        .is_adc(is_adc),
        .is_dma(is_dma)
    );

    uart #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) ut (
        .clk(clk),
        .reset(reset),
        .sel(is_uart),
        .we(bus_we),
        .addr(io_addr[3:0]),
        .wdata(io_wdata),
        .rdata(rdata),
        .tx(uart_tx),
        .rx(uart_rx),
        .irq(uart_irq),
        .ready(uart_ready)
    );

    gpio gp (
        .clk(clk),
        .reset(reset),
        .sel(is_gpio),
        .we(bus_we),
        .addr(io_addr[5:0]),
        .wdata(io_wdata),
        .rdata(gpio_rdata),
        .pin_in(gpio_in),
        .pin_out(gpio_out),
        .pin_dir(gpio_dir),
        .irq(gpio_irq)
    );

    spi sp (
        .clk(clk),
        .reset(reset),
        .sel(is_spi),
        .we(bus_we),
        .addr(io_addr[3:0]),
        .wdata(io_wdata),
        .rdata(spi_rdata),
        .sclk(spi_sclk),
        .mosi(spi_mosi),
        .miso(spi_miso),
        .cs_n(spi_cs_n),
        .irq(spi_irq),
        .ready(spi_ready)
    );

    i2c #(
        .QUARTER(125)
    ) I2C (
        .clk(clk),
        .reset(reset),
        .sel(is_i2c),
        .we(bus_we),
        .addr(io_addr[3:0]),
        .wdata(io_wdata),
        .rdata(i2c_rdata),
        .scl_o(i2c_scl_o),
        .sda_o(i2c_sda_o),
        .sda_i(i2c_sda_i),
        .irq(i2c_irq)
    );

    intc ic (
        .clk(clk),
        .reset(reset),
        .sel(is_intc),
        .we(bus_we),
        .addr(io_addr[3:0]),
        .wdata(io_wdata),
        .rdata(intc_rdata),
        .src({25'b0, adc_irq, dma_irq, i2c_irq, spi_irq, gpio_irq, uart_irq, 1'b0}),
        .irq(irq_ext)
    );

    pwm pw (
        .clk(clk),
        .reset(reset),
        .sel(is_pwm),
        .we(bus_we),
        .addr(io_addr[4:0]),
        .wdata(io_wdata),
        .rdata(pwm_rdata),
        .pwm_out(pwm_out),
        .pwm_en(pwm_en)
    );

    adc ad (
        .clk(clk),
        .reset(reset),
        .sel(is_adc),
        .we(bus_we),
        .addr(io_addr[5:0]),
        .wdata(io_wdata),
        .rdata(adc_rdata),
        .irq(adc_irq),
        .eoc(adc_eoc),
        .channel(adc_channel),
        .den(adc_den),
        .daddr(adc_daddr),
        .drdy(adc_drdy),
        .dout(adc_dout)
    );

    dma dm (
        .clk(clk),
        .reset(reset),
        .sel(is_dma),
        .we(bus_we),
        .addr(io_addr[4:0]),
        .wdata(io_wdata),
        .rdata(dma_rdata),
        .irq(dma_irq),
        .ready({1'b0, spi_ready, uart_ready, 1'b1}),
        .req(dma_req),
        .gnt(gnt),
        .bus_addr(dma_addr),
        .bus_we(dma_we),
        .bus_wdata(dma_wdata),
        .bus_rdata(dev_rdata),
        .ram_we(dma_ram_we),
        .ram_addr(dma_ram_addr),
        .ram_wdata(dma_ram_wdata),
        .ram_word(dma_ram_word)
    );

endmodule
