// SPI Mode 0 slave (CPOL=0, CPHA=0).
// Each transaction frame contains 10 sampled MOSI bits:
//   command bit 0: write frame
//   command bit 1 with no pending address: read-address frame
//   command bit 1 with a pending address: read-data frame
//
// rx_data contains the complete 10-bit frame. During a read-data frame,
// tx_data is returned MSB-first on the next eight MISO sampling edges.

module SPI_Slave (
    input  wire       SS_n,       // Active-low slave select
    input  wire       SCLK,       // SPI serial clock, idle low
    input  wire       MOSI,
    input  wire       rst_n,      // Active-low asynchronous reset
    input  wire       tx_valid,
    input  wire [7:0] tx_data,

    output wire       MISO,
    output reg        rx_valid,
    output reg  [9:0] rx_data
);

    reg [3:0] bit_count;
    reg [9:0] rx_shift;

    // This flag carries the protocol from the address frame to the
    // following read-data frame, including across SS_n deassertion.
    reg read_address_pending;
    reg frame_is_read_address;
    reg frame_is_read_data;

    reg [7:0] tx_latched;
    reg [3:0] tx_bit_count;
    reg miso_reg;

    // A deselected slave releases the shared MISO bus.
    assign MISO = SS_n ? 1'bz : miso_reg;

    // Frame parser. SS_n asynchronously terminates a partial frame and
    // resets only frame-local state; the pending-address flag is separate.
    always @(posedge SCLK or posedge SS_n or negedge rst_n) begin
        if (!rst_n) begin
            bit_count             <= 4'd0;
            rx_shift              <= 10'd0;
            frame_is_read_address <= 1'b0;
            frame_is_read_data    <= 1'b0;
            tx_latched            <= 8'd0;
            tx_bit_count          <= 4'd8;
        end
        else if (SS_n) begin
            bit_count             <= 4'd0;
            rx_shift              <= 10'd0;
            frame_is_read_address <= 1'b0;
            frame_is_read_data    <= 1'b0;
            tx_latched            <= 8'd0;
            tx_bit_count          <= 4'd8;
        end
        else begin
            rx_shift <= {rx_shift[8:0], MOSI};

            // Decode the command bit at the start of each 10-bit frame.
            if (bit_count == 4'd0) begin
                frame_is_read_address <= MOSI && !read_address_pending;
                frame_is_read_data    <= MOSI && read_address_pending;

                if (MOSI && read_address_pending && tx_valid) begin
                    tx_latched   <= tx_data;
                    tx_bit_count <= 4'd0;
                end
                else begin
                    tx_bit_count <= 4'd8;
                end
            end
            else if (frame_is_read_data && (tx_bit_count < 4'd8)) begin
                tx_bit_count <= tx_bit_count + 1'b1;
            end

            if (bit_count == 4'd9)
                bit_count <= 4'd0;
            else
                bit_count <= bit_count + 1'b1;
        end
    end

    // Preserve a completed read address across SS_n deassertion. A write
    // command clears it; a completed read-data frame consumes it.
    always @(posedge SCLK or negedge rst_n) begin
        if (!rst_n) begin
            read_address_pending <= 1'b0;
        end
        else if (!SS_n) begin
            if ((bit_count == 4'd0) && !MOSI) begin
                read_address_pending <= 1'b0;
            end
            else if (bit_count == 4'd9) begin
                if (frame_is_read_address)
                    read_address_pending <= 1'b1;
                else if (frame_is_read_data)
                    read_address_pending <= 1'b0;
            end
        end
    end

    // Register the completed receive word and produce a one-SCLK-cycle
    // valid pulse. These outputs remain stable while the slave is deselected.
    always @(posedge SCLK or negedge rst_n) begin
        if (!rst_n) begin
            rx_data  <= 10'd0;
            rx_valid <= 1'b0;
        end
        else begin
            rx_valid <= 1'b0;
            if (!SS_n && (bit_count == 4'd9)) begin
                rx_data  <= {rx_shift[8:0], MOSI};
                rx_valid <= 1'b1;
            end
        end
    end

    // Change MISO on falling SCLK edges so it is stable before the
    // master's next rising-edge sample (SPI Mode 0).
    always @(negedge SCLK or posedge SS_n or negedge rst_n) begin
        if (!rst_n || SS_n) begin
            miso_reg <= 1'b0;
        end
        else if (frame_is_read_data && (tx_bit_count < 4'd8)) begin
            miso_reg <= tx_latched[7 - tx_bit_count];
        end
        else begin
            miso_reg <= 1'b0;
        end
    end

endmodule