`timescale 1ns/1ps

module SPI_Slave_tb2;

    reg sclk;
    reg ss_n;
    reg mosi;
    reg rst_n;
    reg tx_valid;
    reg [7:0] tx_data;

    wire miso;
    wire rx_valid;
    wire [9:0] rx_data;

    SPI_SLAVE2 DUT (
        .ss_n(ss_n),
        .sclk(sclk),
        .mosi(mosi),
        .rst_n(rst_n),
        .tx_valid(tx_valid),
        .tx_data(tx_data),
        .miso(miso),
        .rx_valid(rx_valid),
        .rx_data(rx_data)
    );

    // SPI Mode 0 clock: idle low, 10 ns period.
    initial begin
        sclk = 1'b0;
        forever #5 sclk = ~sclk;
    end

    // Send one fixed 10-bit frame, MSB first, and sample MISO on rising edges.
    task send_frame;
        input [9:0] frame;
        output [9:0] observed_miso;
        integer i;
        begin
            @(negedge sclk);
            ss_n = 1'b0;
            mosi = frame[9];

            @(posedge sclk);
            #1 observed_miso[9] = miso;

            for (i = 8; i >= 0; i = i - 1) begin
                @(negedge sclk);
                mosi = frame[i];

                @(posedge sclk);
                #1 observed_miso[i] = miso;
            end
        end
    endtask

    task deselect_slave;
        begin
            // Deassert select away from the SCLK edge.
            #2;
            ss_n = 1'b1;
            mosi = 1'b0;
            #1;
            if (miso !== 1'bz)
                $fatal(1, "MISO was not high-impedance while deselected");
        end
    endtask

    reg [9:0] observed;
    initial begin
        ss_n = 1'b1;
        mosi = 1'b0;
        rst_n = 1'b0;
        tx_valid = 1'b0;
        tx_data = 8'h00;
        observed = 10'd0;

        #22;
        rst_n = 1'b1;

        // 1) WRITE frame: command bit 0 followed by nine payload bits.
        send_frame(10'b0_101010101, observed);
        if (rx_valid !== 1'b1 || rx_data !== 10'b0_101010101)
            $fatal(1, "WRITE receive mismatch: valid=%b data=%b", rx_valid, rx_data);
        deselect_slave();

        // 2) READ ADDRESS frame: command bit 1 with no pending address.
        send_frame(10'b1_110011001, observed);
        if (rx_valid !== 1'b1 || rx_data !== 10'b1_110011001)
            $fatal(1, "READ ADDRESS receive mismatch: valid=%b data=%b", rx_valid, rx_data);
        deselect_slave();

        // 3) READ DATA frame: tx_data must be ready at the command-bit edge.
        tx_valid = 1'b1;
        tx_data = 8'h3C;
        send_frame(10'b1_000000000, observed);
        if (rx_valid !== 1'b1 || rx_data !== 10'b1_000000000)
            $fatal(1, "READ DATA receive mismatch: valid=%b data=%b", rx_valid, rx_data);
        if (observed[8:1] !== 8'h3C)
            $fatal(1, "READ DATA transmit mismatch: expected 3C, observed %h", observed[8:1]);
        if (observed[9] !== 1'b0 || observed[0] !== 1'b0)
            $fatal(1, "Unexpected MISO value outside the eight-bit data window");
        tx_valid = 1'b0;
        deselect_slave();

        // 4) The read address is consumed after the read-data frame.
        //    A new command bit 1 therefore starts another address frame.
        tx_valid = 1'b1;
        tx_data = 8'hA5;
        send_frame(10'b1_001100110, observed);
        if (observed[8:1] !== 8'h00)
            $fatal(1, "Read-address phase unexpectedly drove transmit data");
        if (rx_valid !== 1'b1 || rx_data !== 10'b1_001100110)
            $fatal(1, "Second READ ADDRESS receive mismatch");
        deselect_slave();

        // 5) A WRITE command clears any pending read address.
        tx_valid = 1'b0;
        send_frame(10'b0_111000111, observed);
        if (rx_valid !== 1'b1 || rx_data !== 10'b0_111000111)
            $fatal(1, "Second WRITE receive mismatch");
        deselect_slave();

        tx_valid = 1'b1;
        tx_data = 8'hA5;
        send_frame(10'b1_000000000, observed);
        if (observed[8:1] !== 8'h00)
            $fatal(1, "Stale read address was not cleared by WRITE");
        deselect_slave();

        $display("SPI_Slave_tb2: PASS");
        $stop;
    end

endmodule